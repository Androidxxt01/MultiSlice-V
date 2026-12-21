package funkin.play.event;

import funkin.data.event.SongEventSchema;
import funkin.data.event.SongEventSchema.SongEventFieldType;
import funkin.data.song.SongData.SongEventData;
import funkin.graphics.video.VideoManager;

/**
 * Stops a video started with the Play Video event.
 *
 * ```
 * {
 *   "id": STRING, // ID of the video. Empty stops every video.
 * }
 * ```
 */
class StopVideoSongEvent extends SongEvent
{
  public function new()
  {
    super('StopVideo');
  }

  override public function handleEvent(data:SongEventData):Void
  {
    final id:String = data.getString('id') ?? '';
    if (id.length == 0)
    {
      for (videoId in VideoManager.ids())
        VideoManager.stop(videoId);
      return;
    }
    VideoManager.stop(id);
  }

  override public function getTitle():String
  {
    return 'Stop Video';
  }

  override public function getEventSchema():SongEventSchema
  {
    return new SongEventSchema([
      {
        name: 'id',
        title: 'ID',
        type: SongEventFieldType.STRING,
        defaultValue: 'video',
      }
    ]);
  }
}
