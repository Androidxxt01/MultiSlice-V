package funkin.save.data;

import funkin.input.Controls.Device;
import funkin.play.scoring.Scoring;
import funkin.play.scoring.Scoring.ScoringRank;
import funkin.touch.ui.FunkinHitbox;
import funkin.ui.debug.charting.ChartEditorState.ChartEditorLiveInputStyle;
import funkin.ui.debug.charting.ChartEditorState.ChartEditorWaveformFilter;
import funkin.ui.debug.charting.ChartEditorState.ChartEditorWaveformPos;
import funkin.ui.debug.charting.ChartEditorState.ChartEditorTheme;
import thx.semver.Version;
import funkin.save.data.SaveScoreData;
import funkin.save.data.SaveDataOptions;
import funkin.save.data.SaveEditorData;
import funkin.save.data.SaveDataStats;

/**
 * An anonymous structure containing all the user's save data.
 * Isn't stored with JSON, stored with some sort of Haxe built-in serialization?
 */
typedef RawSaveData =
{
  // Flixel save data.
  var volume:Float;
  var mute:Bool;

  /**
   * A semantic versioning string for the save data format.
   */
  var version:Version;

  var api:SaveApiData;

  /**
   * The user's saved scores.
   */
  var scores:SaveHighScoresData;

  /**
   * The user's preferences.
   */
  var options:SaveDataOptions;

  var unlocks:SaveDataUnlocks;

  #if mobile
  /**
   * The user's preferences for mobile.
   */
  var mobileOptions:SaveDataMobileOptions;
  #end

  /**
   * The user's favorited songs in the Freeplay menu,
   * as a list of song IDs.
   */
  var favoriteSongs:Array<String>;

  var mods:SaveDataMods;

  /**
   * The user's preferences specific to the Chart Editor.
   */
  var optionsChartEditor:SaveDataChartEditorOptions;

  /**
   * The user's preferences specific to the Stage Editor.
   */
  var ?optionsStageEditor:SaveDataStageEditorOptions;

  /**
   * The user's preferences specific to the Camera Editor.
   */
  var optionsCameraEditor:SaveDataCameraEditorOptions;

  /**
   * The user's preferences specific to the Asset Editor.
   */
  var optionsAssetEditor:SaveDataAssetEditorOptions;

  /**
   * The user's preferences specific to the Quick Menu.
   */
  var optionsQuickMenu:SaveDataQuickMenuOptions;

  /**
   * Play time, songs played and other numbers about how the game has been played.
   */
  var ?stats:SaveDataStats;

  /**
   * The name the player gave this save profile.
   */
  var ?profileName:String;
};

/**
 * Stores user preferences related to the user's use of external APIs.
 */
typedef SaveApiData =
{
  var newgrounds:SaveApiNewgroundsData;
}

/**
 * Stores user preferences related to the user's use of the Newgrounds API.
 */
typedef SaveApiNewgroundsData =
{
  var sessionId:Null<String>;
}

typedef SaveDataUnlocks =
{
  /**
   * Every time we see the unlock animation for a character,
   * add it to this list so that we don't show it again.
   */
  var charactersSeen:Array<String>;

  /**
   * This is a conditional when the player enters the character state
   * For the first time ever
   */
  var oldChar:Bool;
}

/**
 * An anonymous structure containing options about the user's preferences for mods,
 * and the values of custom options provided by mods.
 */
typedef SaveDataMods =
{
  var enabledMods:Array<String>;
  // TODO: Make this not trip up the serializer when debugging.
  @:jignored
  var modOptions:Map<String, Dynamic>;
}
