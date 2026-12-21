package funkin.assets.loading;

import flixel.util.FlxSignal;
import flixel.util.FlxSignal.FlxTypedSignal;
import funkin.assets.Paths.AssetPath;
import lime.app.Future;
import lime.app.Promise;

/**
 * Loads a list of assets into the cache in the background, a few at a time, most important first,
 * and reports progress. Good for loading screens and for warming up the next menu.
 *
 * ```haxe
 * var queue = new AssetLoadQueue();
 * queue.add(Paths.image('ui/menu/bg'), 10);
 * queue.addAll(stageImages);
 * queue.onProgress.add(p -> bar.value = p);
 * queue.onComplete.add(() -> FlxG.switchState(() -> new MainMenuState()));
 * queue.start();
 * ```
 */
class AssetLoadQueue
{
  /**
   * How many assets load at the same time.
   */
  public var maxActive:Int = 3;

  /**
   * How many assets were added since the queue was created or reset.
   */
  public var total(default, null):Int = 0;

  /**
   * How many assets finished, loaded or not.
   */
  public var done(default, null):Int = 0;

  /**
   * The assets that could not be loaded.
   */
  public var failed(default, null):Array<AssetPath> = [];

  /**
   * Whether `start` was called and the queue has not finished.
   */
  public var running(default, null):Bool = false;

  /**
   * Whether the queue is waiting because of `pause`.
   */
  public var paused(default, null):Bool = false;

  /**
   * How much is done, from `0` to `1`. `1` when the queue is empty.
   */
  public var progress(get, never):Float;

  /**
   * How many assets are waiting to start.
   */
  public var waiting(get, never):Int;

  /**
   * Dispatched after each asset finishes, with the new progress.
   */
  public final onProgress:FlxTypedSignal<Float->Void> = new FlxTypedSignal();

  /**
   * Dispatched after each asset finishes, with whether it loaded.
   */
  public final onItem:FlxTypedSignal<(path:AssetPath, loaded:Bool) -> Void> = new FlxTypedSignal();

  /**
   * Dispatched once everything added so far finished.
   */
  public final onComplete:FlxSignal = new FlxSignal();

  final pending:Array<QueueItem> = [];
  final known:Map<String, QueueItem> = [];
  var active:Int = 0;
  var order:Int = 0;
  var promise:Null<Promise<Bool>> = null;
  var generation:Int = 0;

  public function new(maxActive:Int = 3)
  {
    this.maxActive = maxActive < 1 ? 1 : maxActive;
  }

  /**
   * Adds an asset. Higher `priority` loads first, equal priorities load in the order added.
   * Adding an asset already waiting only raises its priority.
   *
   * @param permanent Keep the asset in the cache forever.
   */
  public function add(path:AssetPath, priority:Int = 0, permanent:Bool = false):AssetLoadQueue
  {
    if (path == null) return this;
    final key:String = path.toString();
    final existing:Null<QueueItem> = known.get(key);
    if (existing != null)
    {
      if (!existing.started && priority > existing.priority)
      {
        existing.priority = priority;
        sortPending();
      }
      if (permanent) existing.permanent = true;
      return this;
    }
    final item:QueueItem = {
      path: path,
      priority: priority,
      permanent: permanent,
      order: order++,
      started: false,
      generation: generation
    };
    known.set(key, item);
    pending.push(item);
    total++;
    sortPending();
    if (running && !paused) pump();
    return this;
  }

  /**
   * Adds several assets with the same priority.
   */
  public function addAll(paths:Array<AssetPath>, priority:Int = 0, permanent:Bool = false):AssetLoadQueue
  {
    for (path in Assets.uniquePaths(paths))
      add(path, priority, permanent);
    return this;
  }

  /**
   * Raises the priority of an asset that is still waiting.
   * @return Whether the asset was waiting.
   */
  public function prioritize(path:AssetPath, priority:Int):Bool
  {
    final item:Null<QueueItem> = known.get(path.toString());
    if (item == null || item.started) return false;
    item.priority = priority;
    sortPending();
    return true;
  }

  /**
   * Starts loading. Finishes right away when nothing was added.
   */
  public function start():AssetLoadQueue
  {
    running = true;
    paused = false;
    pump();
    return this;
  }

  /**
   * Stops starting new assets. The ones already loading still finish.
   */
  public function pause():Void
  {
    paused = true;
  }

  /**
   * Starts new assets again after `pause`.
   */
  public function resume():Void
  {
    if (!paused) return;
    paused = false;
    if (running) pump();
  }

  /**
   * Drops every waiting asset. The ones already loading still finish, then the queue completes.
   */
  public function cancel():Void
  {
    for (item in pending)
      known.remove(item.path.toString());
    total -= pending.length;
    pending.resize(0);
    checkComplete();
  }

  /**
   * A future that completes with `true` when every asset loaded, or `false` when some failed.
   */
  public function toFuture():Future<Bool>
  {
    if (promise == null)
    {
      promise = new Promise<Bool>();
      if (running && active == 0 && pending.length == 0) promise.complete(failed.length == 0);
    }
    return promise.future;
  }

  function pump():Void
  {
    while (running && !paused && active < maxActive && pending.length > 0)
    {
      final item:QueueItem = pending.shift();
      item.started = true;
      active++;
      var future:Null<Future<Bool>> = null;
      try
      {
        future = Assets.cacheAsset(item.path, item.permanent);
      }
      catch (e:Dynamic)
      {
        future = null;
      }
      if (future == null)
      {
        finish(item, false);
        continue;
      }
      future.onComplete(loaded -> finish(item, loaded == true));
      future.onError(_ -> finish(item, false));
    }
    checkComplete();
  }

  function finish(item:QueueItem, loaded:Bool):Void
  {
    if (!item.started || item.generation != generation) return;
    item.started = false;
    active--;
    done++;
    if (!loaded) failed.push(item.path);
    onItem.dispatch(item.path, loaded);
    onProgress.dispatch(progress);
    pump();
  }

  function checkComplete():Void
  {
    if (!running || active > 0 || pending.length > 0) return;
    running = false;
    onComplete.dispatch();
    if (promise != null) promise.complete(failed.length == 0);
  }

  function sortPending():Void
  {
    pending.sort((a, b) -> a.priority != b.priority ? b.priority - a.priority : a.order - b.order);
  }

  function get_progress():Float
  {
    return total <= 0 ? 1 : done / total;
  }

  inline function get_waiting():Int
  {
    return pending.length;
  }

  /**
   * Forgets everything, so the queue can be used again. Assets already loading are ignored.
   */
  public function reset():Void
  {
    pending.resize(0);
    known.clear();
    failed = [];
    total = 0;
    done = 0;
    active = 0;
    running = false;
    paused = false;
    promise = null;
    generation++;
  }

  /**
   * Removes every listener and drops what is waiting.
   */
  public function destroy():Void
  {
    reset();
    onProgress.removeAll();
    onItem.removeAll();
    onComplete.removeAll();
  }
}

private typedef QueueItem =
{
  var path:AssetPath;
  var priority:Int;
  var permanent:Bool;
  var order:Int;
  var started:Bool;
  var generation:Int;
}
