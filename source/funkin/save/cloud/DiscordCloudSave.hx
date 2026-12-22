package funkin.save.cloud;

import flixel.util.FlxSave;
import flixel.util.FlxSignal.FlxTypedSignal;
import haxe.Timer;
import funkin.save.Save;
import funkin.save.backup.AutoSave;
import network.Community;

/**
 * Saves your progress to your Discord account on the MultiSlice server, automatically.
 * Desktop builds with the Discord app log in through it; everything else logs in through the browser.
 * Progress is uploaded a little after each save, and a newer cloud save from another device is
 * downloaded when the game starts (the local one is backed up first).
 */
class DiscordCloudSave
{
  /**
   * The server that keeps the cloud saves.
   */
  public static final SERVER_URL:String = 'https://multislice-online.onrender.com';

  /**
   * Seconds to wait after a save before uploading it, so a burst of saves sends one upload.
   */
  public static var uploadDelay:Float = 20;

  static final BROWSER_POLL_SECONDS:Float = 2.5;

  static final BROWSER_TIMEOUT_SECONDS:Float = 300;

  static final DISCORD_APP_TIMEOUT_SECONDS:Float = 120;

  static final SERVER_WAKE_SECONDS:Float = 90;

  static final SERVER_RETRY_SECONDS:Float = 5;

  /**
   * Fires with a short message whenever the cloud save status changes.
   */
  public static final onStatus:FlxTypedSignal<String->Void> = new FlxTypedSignal<String->Void>();

  /**
   * What the cloud save is doing, in a few words.
   */
  public static var status(default, null):String = 'Not logged in';

  /**
   * True while a login is in progress.
   */
  public static var loggingIn(default, null):Bool = false;

  /**
   * True while a save is being sent or received.
   */
  public static var busy(default, null):Bool = false;

  /**
   * True once the player is logged in with Discord.
   */
  public static var loggedIn(get, never):Bool;

  /**
   * The Discord name of the logged in player.
   */
  public static var userName(get, never):Null<String>;

  /**
   * The time of the last upload or download, in milliseconds, or 0.
   */
  public static var lastSync(get, never):Float;

  static var community:Null<Community> = null;

  static var settings:Null<FlxSave> = null;

  static var initialized:Bool = false;

  static var uploadAt:Float = -1;

  static var browserState:Null<String> = null;

  static var browserStarted:Float = 0;

  static var nextPoll:Float = 0;

  static var waitingForDiscordApp:Bool = false;

  static var discordAppStarted:Float = 0;

  static var syncPending:Bool = false;

  static var serverCheckStarted:Float = -1;

  static var nextServerCheck:Float = -1;

  static var keepsSaves:Bool = true;

  static var resumeAt:Float = -1;

  static var resumeTries:Int = 0;

  /**
   * Starts the cloud save. Resumes the last login and checks the cloud for a newer save.
   */
  public static function init():Void
  {
    if (initialized) return;
    initialized = true;
    FlxG.signals.postUpdate.add(update);
    AutoSave.onSaved.add(onGameSaved);
    lime.app.Application.current.onExit.add(_ -> if (loggedIn && localChanged()) upload(false));

    resumeSession();
  }

  static function resumeSession():Void
  {
    resumeAt = -1;
    final session:String = read('session', '');
    if (session.length == 0) return;
    setStatus('Logging in...');
    client().resume(session, function(profile:Null<CommunityProfile>, error:Null<String>):Void
    {
      if (profile == null)
      {
        if (read('session', '').length == 0) return;
        if (error != null && error.indexOf('Log in') >= 0) forget();
        else if (++resumeTries <= 5) resumeAt = Timer.stamp() + 15 * resumeTries;
        setStatus(error ?? 'Not logged in');
        return;
      }
      resumeTries = 0;
      write('name', displayName(profile));
      setStatus('Logged in as ${displayName(profile)}');
      checkStorage();
      requestSync();
    });
  }

  /**
   * Logs in with Discord. Uses the Discord app when the game can talk to it, the browser otherwise.
   */
  public static function login():Void
  {
    if (loggingIn || loggedIn) return;
    loggingIn = true;
    #if FEATURE_DISCORD_RPC
    final discord = funkin.api.discord.DiscordClient.instance;
    if (discord.socialSdk)
    {
      if (!discord.active) discord.init();
      if (!hxdiscord_rpc.DiscordEvents.authorized) discord.signIn();
      waitingForDiscordApp = true;
      discordAppStarted = Timer.stamp();
      setStatus('Waiting for Discord...');
      return;
    }
    #end
    startBrowserLogin();
  }

  /**
   * Stops a login that is waiting for Discord or the browser.
   */
  public static function cancelLogin():Void
  {
    loggingIn = false;
    waitingForDiscordApp = false;
    browserState = null;
    serverCheckStarted = -1;
    nextServerCheck = -1;
    setStatus(loggedIn ? 'Logged in as ${userName}' : 'Not logged in');
  }

  /**
   * Logs out. The cloud save stays on the server for the next login.
   */
  public static function logout():Void
  {
    cancelLogin();
    if (community != null && community.loggedIn) community.logout();
    forget();
    setStatus('Not logged in');
  }

  /**
   * Uploads the save now if it changed since the last upload.
   */
  public static function saveNow():Void
  {
    if (loggedIn) upload(false);
  }

  static function client():Community
  {
    if (community == null)
    {
      community = new Community(SERVER_URL);
      community.timeout = 30;
      community.onSessionExpired = function():Void
      {
        forget();
        setStatus('Your login expired, log in again');
      };
    }
    return community;
  }

  static function startBrowserLogin():Void
  {
    #if html5
    openBrowserLogin();
    #else
    serverCheckStarted = Timer.stamp();
    nextServerCheck = -1;
    setStatus('Connecting to the server...');
    checkServer();
    #end
  }

  static function checkServer():Void
  {
    final started:Float = serverCheckStarted;
    client().serverInfo(function(info:Null<CommunityInfo>, code:Int, error:Null<String>):Void
    {
      if (!loggingIn || serverCheckStarted != started) return;
      if (info != null)
      {
        serverCheckStarted = -1;
        keepsSaves = info.persistent;
        if (info.browserLogin) openBrowserLogin();
        else
          failLogin('This server has no Discord login yet');
        return;
      }
      final starting:Bool = code == 0 || code == 429 || (code >= 502 && code <= 504);
      if (starting && Timer.stamp() - started < SERVER_WAKE_SECONDS)
      {
        nextServerCheck = Timer.stamp() + SERVER_RETRY_SECONDS;
        setStatus('Waking up the server, this can take a minute...');
        return;
      }
      failLogin(error ?? 'Could not reach the server');
    });
  }

  static function failLogin(message:String):Void
  {
    loggingIn = false;
    browserState = null;
    serverCheckStarted = -1;
    nextServerCheck = -1;
    setStatus(message);
  }

  static function checkStorage():Void
  {
    client().serverInfo(function(info:Null<CommunityInfo>, code:Int, error:Null<String>):Void
    {
      if (info != null) keepsSaves = info.persistent;
    });
  }

  static function openBrowserLogin():Void
  {
    final login = client().startBrowserLogin();
    browserState = login.state;
    browserStarted = Timer.stamp();
    nextPoll = Timer.stamp() + BROWSER_POLL_SECONDS;
    setStatus('Finish the login in your browser');
    funkin.util.system.WindowUtil.openURL(login.url);
  }

  static function update():Void
  {
    final time:Float = Timer.stamp();

    #if FEATURE_DISCORD_RPC
    if (waitingForDiscordApp)
    {
      final token:String = hxdiscord_rpc.DiscordEvents.accessToken;
      if (token.length > 0)
      {
        waitingForDiscordApp = false;
        loginWithToken(token);
      }
      else if (time - discordAppStarted > DISCORD_APP_TIMEOUT_SECONDS)
      {
        waitingForDiscordApp = false;
        startBrowserLogin();
      }
    }
    #end

    if (nextServerCheck >= 0 && time >= nextServerCheck)
    {
      nextServerCheck = -1;
      checkServer();
    }

    if (resumeAt >= 0 && time >= resumeAt)
    {
      if (loggingIn || read('session', '').length == 0) resumeAt = -1;
      else
        resumeSession();
    }

    if (browserState != null && time >= nextPoll)
    {
      nextPoll = time + BROWSER_POLL_SECONDS;
      if (time - browserStarted > BROWSER_TIMEOUT_SECONDS)
      {
        failLogin('The login timed out');
      }
      else
      {
        final state:String = browserState;
        client().pollBrowserLogin(state, function(done:Bool, profile:Null<CommunityProfile>, error:Null<String>):Void
        {
          if (!done || browserState != state) return;
          if (profile == null && isOffline(error)) return;
          browserState = null;
          finishLogin(profile, error);
        });
      }
    }

    if (uploadAt >= 0 && time >= uploadAt && AutoSave.canSaveNow())
    {
      uploadAt = -1;
      upload(false);
    }

    if (syncPending && !busy && canReplaceSave())
    {
      syncPending = false;
      sync();
    }
  }

  static function isOffline(error:Null<String>):Bool
  {
    return error != null && (error.indexOf('Could not reach') == 0 || error.indexOf('The server is starting') == 0);
  }

  static function loginWithToken(token:String):Void
  {
    setStatus('Logging in...');
    client().login(token, finishLogin);
  }

  static function finishLogin(profile:Null<CommunityProfile>, error:Null<String>):Void
  {
    loggingIn = false;
    if (profile == null)
    {
      setStatus(error ?? 'The login failed');
      return;
    }
    write('session', client().session);
    write('name', displayName(profile));
    setStatus('Logged in as ${displayName(profile)}');
    requestSync();
  }

  static function savedMessage():String
  {
    return keepsSaves ? 'Progress saved to Discord' : 'Progress saved, but this server loses it when it restarts';
  }

  static function requestSync():Void
  {
    syncPending = true;
  }

  static function canReplaceSave():Bool
  {
    final state = FlxG.state;
    if (state == null) return false;
    if (Std.isOfType(state, funkin.play.PlayState)) return false;
    if (funkin.ui.transition.Transition.isTransitionActive()) return false;
    return true;
  }

  /**
   * Compares the local save with the cloud and uploads or downloads whichever is newer.
   */
  static function sync():Void
  {
    if (!loggedIn) return;
    busy = true;
    setStatus('Checking the cloud save...');
    client().cloudSaveInfo(function(info:Null<CloudSaveInfo>, error:Null<String>):Void
    {
      busy = false;
      if (info == null)
      {
        setStatus(error ?? 'Could not reach the cloud save');
        return;
      }
      final known:Int = read('revision', 0);
      if (!info.exists || (info.revision == known && info.hash == read('hash', info.hash)))
      {
        if (!info.exists || localChanged()) upload(!info.exists);
        else
          setStatus(savedMessage());
        return;
      }
      download();
    });
  }

  static function download():Void
  {
    busy = true;
    setStatus('Downloading your progress...');
    client().downloadCloudSave(function(info:Null<CloudSaveInfo>, error:Null<String>):Void
    {
      busy = false;
      if (info == null || info.data == null)
      {
        setStatus(error ?? 'There is no cloud save yet');
        return;
      }
      AutoSave.writeBackup();
      if (!Save.importSaveString(info.data))
      {
        setStatus('The cloud save could not be read');
        return;
      }
      write('revision', info.revision);
      write('hash', info.hash);
      write('checksum', localChecksum());
      write('lastSync', Date.now().getTime());
      setStatus('Progress loaded from Discord');
      funkin.ui.transition.Transition.switchState(() -> new funkin.InitState(), {
        assetQuery: funkin.ui.transition.Transition.NO_ASSETS,
        transition: None
      });
    });
  }

  static function upload(force:Bool):Void
  {
    if (!loggedIn || busy) return;
    final data:Null<String> = Save.exportSaveString();
    if (data == null) return;
    final checksum:String = checksumOf(data);
    busy = true;
    setStatus('Saving to Discord...');
    client().uploadCloudSave(data, read('revision', 0), force, deviceName(), function(info:Null<CloudSaveInfo>, error:Null<String>,
        conflict:Null<CloudSaveInfo>):Void
    {
      busy = false;
      if (info != null)
      {
        write('revision', info.revision);
        write('checksum', checksum);
        write('hash', info.hash);
        write('lastSync', Date.now().getTime());
        setStatus(savedMessage());
        return;
      }
      if (conflict != null)
      {
        setStatus('Newer progress found on another device');
        requestSync();
        return;
      }
      setStatus(error ?? 'Could not save to Discord');
      uploadAt = Timer.stamp() + uploadDelay * 3;
    });
  }

  static function onGameSaved(reason:String, written:Bool):Void
  {
    if (!loggedIn || !written) return;
    if (reason == 'exit' || reason == 'terminate')
    {
      upload(false);
      return;
    }
    if (uploadAt < 0) uploadAt = Timer.stamp() + uploadDelay;
  }

  static function localChanged():Bool
  {
    return localChecksum() != read('checksum', '');
  }

  static function localChecksum():String
  {
    final data:Null<String> = Save.exportSaveString();
    return data == null ? '' : checksumOf(data);
  }

  static function checksumOf(data:String):String
  {
    try
    {
      final file:Dynamic = haxe.Json.parse(data);
      if (file != null && file.checksum != null) return Std.string(file.checksum);
    }
    catch (_:Dynamic) {}
    return haxe.crypto.Md5.encode(data);
  }

  static function deviceName():String
  {
    #if android
    return 'Android';
    #elseif ios
    return 'iOS';
    #elseif html5
    return 'Web';
    #elseif windows
    return 'Windows';
    #elseif mac
    return 'macOS';
    #elseif linux
    return 'Linux';
    #else
    return 'Unknown';
    #end
  }

  static function displayName(profile:CommunityProfile):String
  {
    return profile.globalName != null && profile.globalName.length > 0 ? profile.globalName : profile.username;
  }

  static function forget():Void
  {
    write('session', '');
    write('name', '');
    uploadAt = -1;
    syncPending = false;
  }

  static function setStatus(text:String):Void
  {
    status = text;
    onStatus.dispatch(text);
  }

  static function get_loggedIn():Bool
  {
    return community != null && community.loggedIn;
  }

  static function get_userName():Null<String>
  {
    final name:String = read('name', '');
    return name.length > 0 ? name : null;
  }

  static function get_lastSync():Float
  {
    return read('lastSync', 0.0);
  }

  static function store():FlxSave
  {
    if (settings != null) return settings;
    final result:FlxSave = new FlxSave();
    result.bind('discordcloud', 'MultiSlice');
    settings = result;
    return result;
  }

  static function read<T>(field:String, fallback:T):T
  {
    final value:Dynamic = Reflect.field(store().data, field);
    return value == null ? fallback : value;
  }

  static function write(field:String, value:Dynamic):Void
  {
    Reflect.setField(store().data, field, value);
    store().flush();
  }
}
