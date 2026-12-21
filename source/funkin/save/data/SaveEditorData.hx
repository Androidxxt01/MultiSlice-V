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
import funkin.save.data.RawSaveData;
import funkin.save.data.SaveScoreData;
import funkin.save.data.SaveDataOptions;
import funkin.save.data.SaveDataStats;

/**
 * An anonymous structure containing all the user's options and preferences, specific to the Chart Editor.
 */
typedef SaveDataChartEditorOptions =
{
  var ?editorSession:Dynamic;

  /**
   * Whether the Chart Editor created a backup the last time it closed.
   * Prompt the user to load it, then set this back to `false`.
   * @default `false`
   */
  var ?hasBackup:Bool;

  /**
   * Previous files opened in the Chart Editor.
   * @default `[]`
   */
  var ?previousFiles:Array<String>;

  /**
   * Note snapping level in the Chart Editor.
   * @default `3`
   */
  var ?noteQuant:Int;

  /**
   * Grid zoom level index in the Chart Editor.
   * @default `6`
   */
  var ?zoomLevel:Int;

  /**
   * Live input style in the Chart Editor.
   * @default `ChartEditorLiveInputStyle.NumberKeys`
   */
  var ?chartEditorLiveInputStyle:ChartEditorLiveInputStyle;

  /**
   * Where the waveform is placed in the Chart Editor.
   * @default `ChartEditorWaveformPos.Overlay`
   */
  var ?chartEditorWaveformPos:ChartEditorWaveformPos;

  /**
   * Show one instrumental waveform instead of the two vocal waveforms in the Chart Editor.
   * @default `false`
   */
  var ?showInstrumentalWaveform:Bool;

  /**
   * Filter applied to the waveform overlay in the Chart Editor.
   * @default `ChartEditorWaveformFilter.None`
   */
  var ?waveformFilter:ChartEditorWaveformFilter;

  /**
   * Strength of the waveform overlay filter in the Chart Editor, from 0 to 1.
   * @default `0.5`
   */
  var ?waveformFilterStrength:Float;

  /**
   * Theme in the Chart Editor.
   * @default `ChartEditorTheme.Light`
   */
  var ?theme:ChartEditorTheme;

  /**
   * Downscroll in the Chart Editor.
   * @default `false`
   */
  var ?downscroll:Bool;

  /**
   * Show Note Kind Indicator in the Chart Editor.
   * @default `true`
   */
  var ?showNoteKinds:Bool;

  /**
   * Show the difficulty heatmap over the grid in the Chart Editor.
   * @default `false`
   */
  var ?showDifficultyHeatmap:Bool;

  /**
   * Show a reflection under the characters in transparent preview windows in the Chart Editor.
   * @default `true`
   */
  var ?showPreviewReflections:Bool;

  /**
   * Show a line on every beat in the Chart Editor.
   * @default `true`
   */
  var ?showBeatLines:Bool;

  /**
   * Shade every other beat darker in the Chart Editor.
   * @default `false`
   */
  var ?showBeatShading:Bool;

  /**
   * Show a dim line on every snap of the current note snap in the Chart Editor.
   * @default `true`
   */
  var ?showSnapLines:Bool;

  /**
   * Show a line at the cursor's snap in the Chart Editor.
   * @default `true`
   */
  var ?showCursorLine:Bool;

  /**
   * Lay out the Chart Editor grid by time, so BPM changes don't change the scroll speed.
   * @default `false`
   */
  var ?constantScroll:Bool;

  /**
   * How fast the Chart Editor grid scrolls with constant scroll on.
   * @default `1.0`
   */
  var ?constantScrollSpeed:Float;

  /**
   * How large the Chart Editor is drawn, compared to one game pixel per screen pixel.
   * @default `1.45`
   */
  var ?uiScale:Float;

  /**
   * How opaque the grid backing is in the Chart Editor, from 0 to 1.
   * @default `0.92`
   */
  var ?gridBackingAlpha:Float;

  /**
   * Show Subtitles in the Chart Editor.
   * @default `true`
   */
  var ?showSubtitles:Bool;

  /**
   * Metronome volume in the Chart Editor.
   * @default `1.0`
   */
  var ?metronomeVolume:Float;

  /**
   * Hitsound volume (player) in the Chart Editor.
   * @default `1.0`
   */
  var ?hitsoundVolumePlayer:Float;

  /**
   * Hitsound volume (opponent) in the Chart Editor.
   * @default `1.0`
   */
  var ?hitsoundVolumeOpponent:Float;

  /**
   * If true, playtest songs from the current position in the Chart Editor.
   * @default `false`
   */
  var ?playtestStartTime:Bool;

  /**
   * If true, playtest songs with the current audio settings in the Chart Editor.
   * @default `false`
   */
  var ?playtestAudioSettings:Bool;

  /**
   * If true, playtest songs will play the results screen on completion.
   * @default `false`
   */
  var ?playtestResultsSettings:Bool;

  /**
   * If true, playtesting doesn't end the song when you run out of health.
   * @default `false`
   */
  var ?playtestPracticeMode:Bool;

  /**
   * If true, the computer plays the chart when playtesting.
   * @default `false`
   */
  var ?playtestBotPlayMode:Bool;

  /**
   * If true, scripts tied to the song run when playtesting.
   * @default `true`
   */
  var ?playtestSongScripts:Bool;

  /**
   * How close notes must be, in steps, to be highlighted as stacked in the Chart Editor. `0` means exactly the same time.
   * @default `0.0`
   */
  var ?stackedNoteThreshold:Float;

  /**
   * Theme music in the Chart Editor.
   * @default `true`
   */
  var ?themeMusic:Bool;

  /**
   * Instrumental volume in the Chart Editor.
   * @default `1.0`
   */
  var ?instVolume:Float;

  /**
   * Player voice volume in the Chart Editor.
   * @default `1.0`
   */
  var ?playerVoiceVolume:Float;

  /**
   * Opponent voice volume in the Chart Editor.
   * @default `1.0`
   */
  var ?opponentVoiceVolume:Float;

  /**
   * Playback speed in the Chart Editor.
   * @default `1.0`
   */
  var ?playbackSpeed:Float;

  /**
   * The ids of the items hidden from the Chart Editor's bottom bar, picked by right clicking it.
   * @default `['playbarStepNum', 'playbarSelectedNotes', 'playbarSpeed']`
   */
  var ?hiddenPlaybarItems:Array<String>;

  /**
   * Whether the volume mixer bar above the Chart Editor's bottom bar is shown.
   * @default `false`
   */
  var ?showPlaybarMixer:Bool;
}

/**
 * An anonymous structure containing all the user's options and preferences, specific to the removed Stage Editor.
 * Only kept so older saves still parse.
 */
typedef SaveDataStageEditorOptions =
{
  // a lot of these things were copied from savedatacharteditoroptions

  /**
   * Whether the Stage Editor created a backup the last time it closed.
   * Prompt the user to load it, then set this back to `false`.
   * @default `false`
   */
  var ?hasBackup:Bool;

  /**
   * Previous files opened in the Stage Editor.
   * @default `[]`
   */
  var ?previousFiles:Array<String>;

  /**
   * The Step at which an Object or Character is moved.
   * @default `1px`
   */
  var ?moveStep:String;

  /**
   * The Step at which an Object is rotated.
   * @default `5`
   */
  var ?angleStep:Float;

  /**
   * Theme in the Stage Editor, either `Light` or `Dark`.
   */
  var ?theme:String;

  /**
   * The BF character ID used in testing stages.
   * @default bf
   */
  var ?bfChar:String;

  /**
   * The GF character ID used in testing stages.
   * @default gf
   */
  var ?gfChar:String;

  /**
   * The Dad character ID used in testing stages.
   * @default dad
   */
  var ?dadChar:String;
}

/**
 * An anonymous structure containing all the user's options and preferences, specific to the Asset Editor.
 */
typedef SaveDataAssetEditorOptions =
{
  /**
   * Stage files opened or saved in the Asset Editor, newest first.
   * @default `[]`
   */
  var ?previousStageFiles:Array<String>;

  /**
   * The size of the Stage Editor grid, in pixels.
   * @default `32`
   */
  var ?gridSize:Int;

  /**
   * Whether dragged props snap to the grid.
   * @default `false`
   */
  var ?snapToGrid:Bool;

  /**
   * Whether the grid is drawn over the stage.
   * @default `false`
   */
  var ?showGrid:Bool;

  /**
   * Whether the galaxy is drawn behind the stage instead of the checkerboard.
   * @default `true`
   */
  var ?galaxyBackground:Bool;
}

/**
 * An anonymous structure containing all the user's options and preferences, specific to the Camera Editor.
 */
typedef SaveDataCameraEditorOptions =
{
  /**
   * Whether the Camera Editor created a backup the last time it closed.
   * Prompt the user to load it, then set this back to `false`.
   * @default `false`
   */
  var ?hasBackup:Bool;

  /**
   * Previous files opened in the Camera Editor.
   * @default `[]`
   */
  var ?previousFiles:Array<String>;

  /**
   * Theme in the Camera Editor.
   * @default `ChartEditorTheme.Light`
   */
  var ?theme:ChartEditorTheme;

  /**
   * Whether the timeline zooms around the playhead rather than the cursor.
   * @default `false`
   */
  var ?zoomToPlayhead:Bool;

  /**
   * Whether the camera preview is fitted to the viewport.
   * @default `false`
   */
  var ?fitCameraToViewport:Bool;
}

typedef SaveDataQuickMenuOptions =
{
  /**
   * Whether the user has been given the prompt for the 'tab' inactivity screen (as a tutorial) yet.
   */
  var ?firstRun:Bool;
}
