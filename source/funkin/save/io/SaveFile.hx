package funkin.save.io;

import funkin.save.Save;
import funkin.util.file.FileUtil;

/**
 * Reads and writes `multislice.save` files: the save data serialized, encoded in base64 and wrapped
 * in a small JSON header with the engine version, the save version, the date and a checksum.
 */
@:nullSafety
@:access(funkin.save.Save)
class SaveFile
{
  public static final HEADER:String = 'MULTISLICE_SAVE';

  /**
   * Turns raw save data into the text of a `multislice.save` file.
   */
  public static function export(data:Dynamic, ?profileName:String):String
  {
    final serializer:haxe.Serializer = new haxe.Serializer();
    serializer.useCache = true;
    serializer.serialize(data);
    final payload:String = haxe.crypto.Base64.encode(haxe.io.Bytes.ofString(serializer.toString()));
    return haxe.Json.stringify({
      format: HEADER,
      encoding: 'haxe',
      engine: Constants.VERSION,
      saveVersion: Std.string(Save.SAVE_DATA_VERSION),
      profile: profileName ?? Reflect.field(data, 'profileName'),
      date: Date.now().toString(),
      checksum: haxe.crypto.Sha256.encode(payload),
      data: payload
    }, null, ' ');
  }

  /**
   * Reads the text of a `multislice.save` file. Returns null when it is not one, is damaged or
   * its checksum does not match.
   */
  public static function parse(content:Null<String>):Null<Dynamic>
  {
    if (content == null || content.length == 0) return null;
    try
    {
      final file:Dynamic = haxe.Json.parse(content);
      if (file == null || file.format != HEADER) return null;
      final payload:Null<String> = file.data;
      if (payload == null) return null;
      if (file.checksum != null && file.checksum != haxe.crypto.Sha256.encode(payload)) return null;
      final decoded:String = haxe.crypto.Base64.decode(payload).toString();
      final data:Dynamic = file.encoding == 'haxe' ? haxe.Unserializer.run(decoded) : haxe.Json.parse(decoded);
      if (data == null || data.version == null) return null;
      Save.repairData(data);
      return data;
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  /**
   * Reads only the header of a `multislice.save` file: engine version, save version, profile name and date.
   */
  public static function describe(content:Null<String>):Null<{engine:String, saveVersion:String, profile:Null<String>, date:String}>
  {
    if (content == null || content.length == 0) return null;
    try
    {
      final file:Dynamic = haxe.Json.parse(content);
      if (file == null || file.format != HEADER) return null;
      return {
        engine: Std.string(file.engine),
        saveVersion: Std.string(file.saveVersion),
        profile: file.profile,
        date: Std.string(file.date)
      };
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  public static function saveToFile(?onSave:String->Void, ?onCancel:Void->Void, chooseFolder:Bool = false):Void
  {
    final save:Null<Save> = Save._instance;
    if (save == null)
    {
      if (onCancel != null) onCancel();
      return;
    }
    final bytes:haxe.io.Bytes = haxe.io.Bytes.ofString(save.exportMultiSliceSave());
    #if android
    funkin.external.android.FileDialogUtil.saveBytesIntoFolder(Save.MULTISLICE_SAVE_FILE, bytes, onSave, onCancel, chooseFolder);
    #else
    FileUtil.saveFile('Save Game', bytes, [FileUtil.FILE_FILTER_MULTISLICE_SAVE], onSave, onCancel, Save.MULTISLICE_SAVE_FILE);
    #end
  }

  public static function loadFromFile(onLoad:Void->Void, onError:String->Void, ?onCancel:Void->Void):Void
  {
    FileUtil.browseForFile('Load Game', [FileUtil.FILE_FILTER_MULTISLICE_SAVE], function(file:funkin.util.file.FileUtil.SelectedFileData):Void
    {
      final content:Null<String> = file?.bytes?.toString();
      final data:Null<Dynamic> = parse(content);
      if (data == null)
      {
        onError('This file is not a valid multislice.save file.');
        return;
      }
      Save.applyLoadedData(data);
      onLoad();
    }, onCancel);
  }
}
