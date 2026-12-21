package funkin.save.data;

/**
 * Numbers about how the game has been played, kept in the save.
 */
typedef SaveDataStats =
{
  /**
   * Seconds the game has been open and focused.
   */
  var playTime:Float;

  /**
   * Seconds spent inside songs.
   */
  var songTime:Float;

  /**
   * How many times the game was started.
   */
  var sessions:Int;

  var songsPlayed:Int;
  var songsCleared:Int;
  var notesHit:Int;
  var notesMissed:Int;
  var gameOvers:Int;

  /**
   * Biggest combo ever reached.
   */
  var bestCombo:Int;

  /**
   * When the save was first played and last played, as `Date.getTime()` values.
   */
  var firstPlayed:Float;

  var lastPlayed:Float;

  /**
   * How many times each song was started, by song ID.
   */
  var songPlays:Map<String, Int>;
}
