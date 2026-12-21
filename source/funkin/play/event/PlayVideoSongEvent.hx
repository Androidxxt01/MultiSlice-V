package funkin.play.event;

import funkin.data.event.SongEventSchema;
import funkin.data.event.SongEventSchema.SongEventFieldType;
import funkin.data.song.SongData.SongEventData;
import funkin.graphics.video.VideoManager;
import funkin.graphics.video.VideoManager.GameplayVideoLayer;

/**
 * Plays a video during the song, on the stage, the HUD or over the whole screen.
 * The video can follow the song, so it stays in step through lag, pauses and seeking.
 *
 * ```
 * {
 *   "id": STRING, // Name used to stop or replace the video.
 *   "path": STRING, // Video path inside the assets, like `gameplay/songs/bopeebo/flash`. The extension is optional.
 *   "layer": ENUM, // stage, hud or screen.
 *   "syncToSong": BOOL,
 *   "loop": BOOL,
 *   "muted": BOOL,
 *   "x": FLOAT, "y": FLOAT, "scale": FLOAT, "alpha": FLOAT, "zIndex": INTEGER,
 *   "chromaKey": STRING, // Color to remove, like "#00FF00". Empty for none.
 * }
 * ```
 */
class PlayVideoSongEvent extends SongEvent
{
  public function new()
  {
    super('PlayVideo');
  }

  override public function handleEvent(data:SongEventData):Void
  {
    if (PlayState.instance == null) return;

    final path:String = data.getString('path') ?? '';
    if (path.length == 0) return;

    final layer:GameplayVideoLayer = data.getString('layer') ?? 'stage';
    final chroma:String = data.getString('chromaKey') ?? '';
    final x:Null<Float> = data.getFloat('x');
    final y:Null<Float> = data.getFloat('y');

    final ext:Null<String> = new haxe.io.Path(path).ext;
    final assetPath = funkin.assets.Paths.video(ext == null ? path : haxe.io.Path.withoutExtension(path), ext ?? Constants.EXT_VIDEO, false);

    VideoManager.play(data.getString('id') ?? 'video', assetPath, {
      layer: layer,
      syncToSong: data.getBool('syncToSong') ?? true,
      songOffset: data.time,
      loop: data.getBool('loop') ?? false,
      muted: data.getBool('muted') ?? false,
      x: layer == STAGE ? x : null,
      y: layer == STAGE ? y : null,
      scale: data.getFloat('scale'),
      alpha: data.getFloat('alpha') ?? 1,
      zIndex: data.getInt('zIndex') ?? 0,
      chromaKey: chroma.length > 0 ? flixel.util.FlxColor.fromString(chroma) : null,
    });
  }

  override public function getTitle():String
  {
    return 'Play Video';
  }

  override public function getEventSchema():SongEventSchema
  {
    return new SongEventSchema([
      {
        name: 'id',
        title: 'ID',
        type: SongEventFieldType.STRING,
        defaultValue: 'video',
      },
      {
        name: 'path',
        title: 'Video Path',
        type: SongEventFieldType.STRING,
        defaultValue: '',
      },
      {
        name: 'layer',
        title: 'Layer',
        type: SongEventFieldType.ENUM,
        defaultValue: 'stage',
        keys: ['Stage' => 'stage', 'HUD' => 'hud', 'Screen' => 'screen'],
      },
      {
        name: 'syncToSong',
        title: 'Sync To Song',
        type: SongEventFieldType.BOOL,
        defaultValue: true,
      },
      {
        name: 'loop',
        title: 'Loop',
        type: SongEventFieldType.BOOL,
        defaultValue: false,
      },
      {
        name: 'muted',
        title: 'Muted',
        type: SongEventFieldType.BOOL,
        defaultValue: false,
      },
      {
        name: 'x',
        title: 'X (Stage)',
        type: SongEventFieldType.FLOAT,
        defaultValue: 0.0,
      },
      {
        name: 'y',
        title: 'Y (Stage)',
        type: SongEventFieldType.FLOAT,
        defaultValue: 0.0,
      },
      {
        name: 'scale',
        title: 'Scale',
        type: SongEventFieldType.FLOAT,
        defaultValue: 1.0,
      },
      {
        name: 'alpha',
        title: 'Alpha',
        type: SongEventFieldType.FLOAT,
        defaultValue: 1.0,
        min: 0,
        max: 1,
      },
      {
        name: 'zIndex',
        title: 'Z Index (Stage)',
        type: SongEventFieldType.INTEGER,
        defaultValue: 0,
      },
      {
        name: 'chromaKey',
        title: 'Chroma Key Color',
        type: SongEventFieldType.STRING,
        defaultValue: '',
      }
    ]);
  }
}
