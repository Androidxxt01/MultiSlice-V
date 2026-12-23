package funkin.graphics.texture;

import lime.system.MemoryMonitor;
import lime.system.MemoryPressure;
import openfl.display.RenderStats;
import openfl.utils.TextureFit;

class TextureBudget
{
  public static inline final MIN_SIZE:Int = 2048;
  public static inline final BUDGET_SHARE:Float = 0.3;
  public static inline final PRELOAD_SHARE:Float = 0.6;

  static var started:Bool = false;
  static var lastUsed:Float = 0;
  static var framesSinceCount:Int = 0;
  #if target.threaded
  static var mainThread:sys.thread.Thread;
  #end

  public static function init():Void
  {
    if (started) return;
    started = true;

    #if mobile
    TextureFit.maxSize = switch (funkin.util.mobile.DeviceTierUtil.tier)
    {
      case LOW: 2048;
      case MID: 4096;
      default: 0;
    };
    TextureFit.pack16 = funkin.util.mobile.DeviceTierUtil.tier == LOW;
    #end

    final memory:Float = deviceMemoryMB();
    if (memory > 0) TextureFit.memoryBudget = memory * 1024 * 1024 * BUDGET_SHARE;

    #if ios
    ios.device.Memory.startMonitoring();
    final iosLimit:Float = ios.device.Memory.limit;
    if (iosLimit > 0) TextureFit.memoryBudget = iosLimit * BUDGET_SHARE;
    ios.device.Memory.onWarning.add(() -> onPressure(MemoryPressure.HIGH));
    #end

    #if target.threaded
    mainThread = sys.thread.Thread.current();
    FlxG.signals.postUpdate.add(() -> {
      if (++framesSinceCount < 30) return;
      framesSinceCount = 0;
      used();
    });
    TextureFit.usage = () -> sys.thread.Thread.current() == mainThread ? used() : lastUsed;
    #else
    TextureFit.usage = used;
    #end
    #if sys
    TextureFit.sourceSizeOf = polymod.mods.ModTextures.sourceSize;
    FlxG.signals.postUpdate.add(() -> polymod.mods.ModTextures.update());
    #end
    RenderStats.onUploadFailed.add(onUploadFailed);
    #if macos
    MemoryMonitor.moderateRatio = 0;
    MemoryMonitor.highRatio = 0;
    MemoryMonitor.criticalRatio = 0;
    hxcpp.Memory.onPressure(level -> onPressure(systemPressure(level)));
    MemoryMonitor.onSample.add((_, _) -> hxcpp.Memory.poll());
    #end
    MemoryMonitor.onPressureChange.add(onPressure);
    MemoryMonitor.start();
  }

  public static function used():Float
  {
    return lastUsed = Math.max(FlxG.bitmap.textureMemory(), RenderStats.gpuMemory);
  }

  public static function hasRoom(share:Float = PRELOAD_SHARE):Bool
  {
    #if macos
    if (systemPressure(hxcpp.Memory.pressure) >= MemoryPressure.HIGH) return false;
    #else
    if (MemoryMonitor.running && MemoryMonitor.pressure >= MemoryPressure.HIGH) return false;
    #end
    final budget:Float = TextureFit.memoryBudget;
    return budget <= 0 || used() < budget * share;
  }

  public static function diskLimit():Int
  {
    #if mobile
    return switch (funkin.util.mobile.DeviceTierUtil.tier)
    {
      case LOW: 2048;
      default: 4096;
    };
    #else
    return 0;
    #end
  }

  #if sys
  public static var shrinkModTextures:Bool = true;

  public static function prepareModDir(dir:String):Null<polymod.mods.ModTextures.ModTextureReport>
  {
    if (!sys.FileSystem.exists(dir) || !sys.FileSystem.isDirectory(dir)) return null;
    var report:Null<polymod.mods.ModTextures.ModTextureReport> = null;
    final limit:Int = diskLimit();
    try
    {
      if (shrinkModTextures && limit > 0 && !polymod.mods.ModTextures.isOptimizing(dir) && !polymod.mods.ModTextures.isUpToDate(dir, limit))
      {
        polymod.mods.ModTextures.optimizeInBackground(dir, limit, (result) ->
        {
          if (result.shrunk.length > 0)
            lime.utils.Log.info('Shrunk ${result.shrunk.length} big images in $dir to ${limit}px, saved ${RenderStats.formatBytes(result.savedBytes)}');
          if (result.failed.length > 0) lime.utils.Log.warn('Could not shrink ${result.failed.join(', ')} in $dir');
        });
      }
    }
    catch (e:Dynamic)
    {
      lime.utils.Log.warn('Could not shrink the images in $dir: $e');
    }
    polymod.mods.ModTextures.register(dir);
    return report;
  }
  #end

  public static function setLimit(size:Int):Void
  {
    TextureFit.maxSize = size <= 0 ? 0 : Std.int(Math.max(MIN_SIZE, size));
  }

  static function deviceMemoryMB():Float
  {
    #if android
    return funkin.external.android.DeviceUtil.getTotalMemory();
    #elseif ios
    return extension.macro.apple.Device.memoryMB();
    #else
    return 0;
    #end
  }

  static function onUploadFailed(width:Int, height:Int, error:String):Void
  {
    FlxG.log.warn('Texture upload failed: ${width}x${height} $error');
    if (error != 'OUT_OF_MEMORY') return;
    final current:Int = TextureFit.limit();
    if (current <= MIN_SIZE) return;
    setLimit(current > 0 ? Std.int(current / 2) : 4096);
    FlxG.log.warn('Out of texture memory, big images now load at up to ${TextureFit.limit()}px');
  }

  #if macos
  static function systemPressure(level:hxcpp.Memory.MemoryPressure):MemoryPressure
  {
    return switch (level)
    {
      case Critical: MemoryPressure.CRITICAL;
      case Moderate: MemoryPressure.HIGH;
      default: MemoryPressure.NORMAL;
    };
  }
  #end

  static function onPressure(pressure:MemoryPressure):Void
  {
    if (pressure < MemoryPressure.HIGH) return;
    FlxG.log.warn('Memory pressure is ${pressure.toString()}: ${MemoryMonitor.report()}');
    final current:Int = TextureFit.limit();
    if (current > MIN_SIZE) setLimit(current > 0 ? Std.int(current / 2) : 4096);
    TextureFit.pack16 = true;
    if (pressure == MemoryPressure.CRITICAL)
    {
      #if cpp
      cpp.vm.Gc.run(true);
      cpp.vm.Gc.compact();
      hxcpp.Memory.trim();
      #end
    }
  }

  public static function report():String
  {
    return [MemoryMonitor.report(), TextureFit.report(), AdaptiveSprites.report(), 'failed uploads: ${RenderStats.failedUploads}' + (RenderStats.lastUploadError.length > 0 ? ' (last: ${RenderStats.lastUploadError})' : ''),
      FlxG.bitmap.memoryReport(8)].join('\n');
  }
}
