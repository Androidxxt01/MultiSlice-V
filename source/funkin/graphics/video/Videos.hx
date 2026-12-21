package funkin.graphics.video;

import funkin.assets.Paths.AssetPath;
import funkin.assets.cache.FunkinAssetCache;
import funkin.graphics.video.platform.IPlatformVideo;
import lime.app.Future;
#if html5
import funkin.graphics.video.platform.WebVideo;
#end
#if hxvlc
import funkin.graphics.video.platform.NativeVideo;
#end

/**
 * Shared helpers for videos: making a player for this platform, finding a file that can be played,
 * matching subtitles and still images, and loading videos ahead of time.
 */
class Videos
{
  /**
   * Video file types tried, in order, when the asked one is missing.
   */
  public static final EXTENSIONS:Array<String> = ['mp4', 'webm', 'mov', 'm4v', 'mkv', 'ogv'];

  /**
   * Image file types tried when no video can be played.
   */
  public static final IMAGE_EXTENSIONS:Array<String> = ['png', 'jpg', 'jpeg'];

  /**
   * Whether this build can play videos at all.
   */
  public static var available(get, never):Bool;

  static function get_available():Bool
  {
    #if NO_FEATURE_VIDEO_PLAYBACK
    return false;
    #elseif (hxvlc || html5)
    return true;
    #else
    return false;
    #end
  }

  /**
   * Makes a video player for this platform.
   * @param fitToScreen Whether the video is scaled to fit the screen.
   * @return The player, or `null` when videos are not supported.
   */
  public static function create(fitToScreen:Bool = true):Null<IPlatformVideo>
  {
    if (!available) return null;

    #if html5
    final video:WebVideo = new WebVideo();
    video.fitToScreen = fitToScreen;
    return video;
    #elseif hxvlc
    final video:NativeVideo = new NativeVideo();
    video.fitToScreen = fitToScreen;
    return video;
    #else
    return null;
    #end
  }

  /**
   * Makes a player and loads a video into it.
   * @return The player, or `null` when the video could not be loaded.
   */
  public static function load(assetPath:AssetPath, ?onFinished:Void->Void, fitToScreen:Bool = true):Null<IPlatformVideo>
  {
    final resolved:Null<AssetPath> = resolve(assetPath);
    if (resolved == null) return null;

    final video:Null<IPlatformVideo> = create(fitToScreen);
    if (video == null) return null;

    if (!video.loadAsset(resolved, onFinished ?? () -> {}))
    {
      video.getVideoSprite().destroy();
      return null;
    }

    return video;
  }

  /**
   * Finds a video that can be played: the asked file, or the same name with another video type.
   * @return The playable path, or `null` when none exists.
   */
  public static function resolve(assetPath:Null<AssetPath>):Null<AssetPath>
  {
    if (assetPath == null) return null;
    if (assetPath.exists()) return assetPath;

    for (ext in EXTENSIONS)
    {
      if (ext == assetPath.ext) continue;
      final other:AssetPath = withExtension(assetPath, ext);
      if (other.exists()) return other;
    }

    return null;
  }

  /**
   * The subtitles that go with a video: the same name with `.srt`.
   * @return The subtitle path, or `null` when there is none.
   */
  public static function subtitlesFor(assetPath:Null<AssetPath>):Null<AssetPath>
  {
    if (assetPath == null) return null;
    final srt:AssetPath = withExtension(assetPath, 'srt');
    return srt.exists() ? srt : null;
  }

  /**
   * A still image with the same name as the video, shown when the video cannot be played.
   * @return The image path, or `null` when there is none.
   */
  public static function fallbackImage(assetPath:Null<AssetPath>):Null<AssetPath>
  {
    if (assetPath == null) return null;

    for (ext in IMAGE_EXTENSIONS)
    {
      final image:AssetPath = withExtension(assetPath, ext);
      if (image.exists()) return image;
    }

    return null;
  }

  /**
   * Loads the file of a video into memory ahead of time, so it starts without a hitch.
   * Only native builds read videos from memory; on the web this does nothing.
   * @param permanent Keeps the file between state switches.
   * @return Whether the file was loaded.
   */
  public static function preload(assetPath:Null<AssetPath>, permanent:Bool = false):Future<Bool>
  {
    #if hxvlc
    final resolved:Null<AssetPath> = resolve(assetPath);
    if (resolved == null) return Future.withValue(false);
    if (FunkinAssetCache.instance.hasBytes(resolved.toString())) return Future.withValue(true);
    return FunkinAssetCache.instance.cacheBytes(resolved, permanent);
    #else
    return Future.withValue(false);
    #end
  }

  /**
   * @return Whether the file of a video is already in memory.
   */
  public static function isPreloaded(assetPath:Null<AssetPath>):Bool
  {
    final resolved:Null<AssetPath> = resolve(assetPath);
    return resolved != null && FunkinAssetCache.instance.hasBytes(resolved.toString());
  }

  /**
   * Formats milliseconds as `m:ss`.
   */
  public static function formatTime(milliseconds:Float):String
  {
    final total:Int = Std.int(Math.max(0, milliseconds) / 1000);
    final seconds:Int = total % 60;
    return '${Std.int(total / 60)}:${seconds < 10 ? '0' : ''}$seconds';
  }

  static function withExtension(assetPath:AssetPath, ext:String):AssetPath
  {
    return @:privateAccess new AssetPath(assetPath.id, ext, assetPath.library);
  }
}
