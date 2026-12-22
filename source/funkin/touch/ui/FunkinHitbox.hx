package funkin.touch.ui;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.effects.FlxRipple;
import funkin.touch.ui.HitboxLayout.HitboxHintLayout;
import flixel.graphics.FlxGraphic;
import flixel.group.FlxSpriteGroup;
import flixel.input.actions.FlxActionInput;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxDestroyUtil;
import flixel.util.FlxSignal;
import funkin.graphics.FunkinSprite;
import funkin.graphics.shaders.HSVShader;
import funkin.touch.input.ControlsHandler;
import funkin.play.notes.NoteDirection;
import funkin.play.notes.Strumline;
import openfl.display.BitmapData;
import openfl.display.Shape;
import openfl.geom.Matrix;
import openfl.Vector;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.play.notes.notestyle.NoteStyle;
import funkin.data.animation.AnimationData;
import funkin.util.assets.FlxAnimationUtil;
import funkin.ui.scaling.FullScreenScaleMode;

enum FunkinHintAlphaStyle
{
  INVISIBLE_TILL_PRESS;
  VISIBLE_TILL_PRESS;
}

/**
 * The `FunkinHint` class represents a button with HSV color properties, allowing hue and saturation adjustments.
 */
@:nullSafety
class FunkinHint extends FunkinButton
{
  /**
   * A map defining different alpha styles for hint visibility during press and release states.
   *
   * Each style is represented as a key with an associated array of two alpha values:
   * - The first value corresponds to the alpha when the hint is pressed.
   * - The second value corresponds to the alpha when the hint is not pressed.
   * - The third value corresponds to the duration it'll take to tween between the two values.
   */
  static final HINT_ALPHA_STYLE:Map<FunkinHintAlphaStyle, Array<Float>> = [
    INVISIBLE_TILL_PRESS => [0.3, 0.00001, 0.01],
    VISIBLE_TILL_PRESS => [0.4, 0.2, 0.08]
  ];

  /**
   * The direction of the note associated with the button.
   */
  var noteDirection:NoteDirection;

  /**
   * The label associated with the button.
   */
  var label:Null<FunkinSprite>;

  /**
   * The tween used to animate the alpha changes of the button.
   */
  var labelAlphaTween:Null<FlxTween>;

  /**
   * The HSV shader used to adjust the hue and saturation of the button.
   */
  var hsvShader:HSVShader;

  /**
   * The tween used to animate the alpha changes of the button.
   */
  var alphaTween:Null<FlxTween>;

  var followTarget:Null<Strumline>;
  var followTargetSize:Bool = false;

  public var invisible:Bool = false;

  /**
   * The local player this hint belongs to, 1 or 2.
   */
  public var player:Int = 1;

  public var edgeTolerance:Float = 0;

  public var tint:FlxColor = FlxColor.WHITE;

  /**
   * Creates a new `FunkinHint` object.
   *
   * @param x The x position of the button.
   * @param y The y position of the button.
   * @param noteDirection The direction of the note the button represents (e.g. left, right).
   * @param label An graphic to display as the label on the button.
   */
  public function new(x:Float, y:Float, noteDirection:NoteDirection, label:Null<FlxGraphic>):Void
  {
    super(x, y);

    this.noteDirection = noteDirection;

    if (label != null)
    {
      this.label = new FunkinSprite(x, y);
      this.label.loadGraphic(label);
    }

    hsvShader = new HSVShader();
    hsvShader.hue = 1.0;
    hsvShader.saturation = 1.0;
    hsvShader.value = 1.0;
    shader = hsvShader;
  }

  /**
   * Initializes alpha tween animations for the button.
   *
   * @param style The alpha style to use.
   */
  public function initTween(style:FunkinHintAlphaStyle):Void
  {
    final styleAlpha:Null<Array<Float>> = HINT_ALPHA_STYLE.get(style);
    final swapValues:Bool = style == VISIBLE_TILL_PRESS;

    if (styleAlpha == null || styleAlpha.length < 2) return;
    final opacity:Float = Math.max(0.05, Preferences.hitboxOpacity / 100);
    final hintAlpha:Array<Float> = [
      Math.min(1, styleAlpha[0] * opacity),
      Math.max(0.00001, Math.min(1, styleAlpha[1] * opacity)),
      styleAlpha.length > 2 ? styleAlpha[2] : 0.05
    ];

    function createTween(targetAlpha:Float, transitionTime:Float, isPressed:Bool):Void
    {
      alphaTween?.cancel();
      alphaTween = FlxTween.tween(this, {
        alpha: targetAlpha
      }, transitionTime, {
        ease: FlxEase.circInOut
      });

      if (label != null)
      {
        labelAlphaTween?.cancel();
        labelAlphaTween = FlxTween.tween(label, {
          alpha: (hintAlpha[0] + hintAlpha[1]) - targetAlpha
        }, transitionTime, {
          ease: FlxEase.circInOut
        });
      }
    }

    onDown.add(createTween.bind(hintAlpha[swapValues ? 1 : 0], hintAlpha[2], true));
    onUp.add(createTween.bind(hintAlpha[swapValues ? 0 : 1], hintAlpha[2], false));
    onOut.add(createTween.bind(hintAlpha[swapValues ? 0 : 1], hintAlpha[2], false));

    alpha = hintAlpha[swapValues ? 0 : 1];

    if (label != null && hintAlpha != null) label.alpha = hintAlpha[0];
  }

  /**
   * Makes the hitbox follow the specified strumline.
   *
   * @param strumline The strumline instance that the hitbox should follow.
   * @param followTargetSize A boolean indicating whether the hitbox should adjust its size based on the strumline spacing. Default is true.
   */
  public function follow(strumline:Strumline, followTargetSize:Bool = true):Void
  {
    this.followTargetSize = followTargetSize;
    followTarget = strumline;
  }

  /**
   * Desaturates the button, setting its saturation to 0.2.
   */
  public function desaturate():Void
  {
    hsvShader.saturation = 0.2;
  }

  /**
   * Sets the hue of the button.
   *
   * @param hue The new hue value.
   */
  public function setHue(hue:Float):Void
  {
    hsvShader.hue = hue;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (followTarget != null)
    {
      @:privateAccess
      {
        final strum = followTarget.getByDirection(noteDirection);
        final strumOffsets:Array<Float> = followTarget.noteStyle.getStrumlineOffsets();
        final spacing:Float = Strumline.NOTE_SPACING * followTarget.noteSpacingScale * followTarget.strumlineScale.x;
        final hintCenterX:Float = strum.x - Strumline.INITIAL_OFFSET - strumOffsets[0] + Strumline.STRUMLINE_SIZE / 2 - Strumline.NUDGE;
        final hintTop:Float = strum.y - strumOffsets[1] - 220;

        if (followTargetSize) setSize(spacing * 1.18, FlxG.height - hintTop);
        setPosition(hintCenterX - width / 2, hintTop);
      }
    }
  }

  override public function draw():Void
  {
    if (invisible || hiddenByController) return;

    super.draw();

    if (label != null && label.visible)
    {
      label.cameras = _cameras;
      label.draw();
    }
  }

  #if FLX_DEBUG
  override public function drawDebug():Void
  {
    super.drawDebug();

    if (label != null) label.drawDebug();
  }
  #end

  /**
   * Cleans up memory used by the `FunkinHint`.
   */
  override public function destroy():Void
  {
    if (alphaTween != null) alphaTween = FlxDestroyUtil.destroy(alphaTween);

    if (labelAlphaTween != null) labelAlphaTween = FlxDestroyUtil.destroy(labelAlphaTween);

    if (label != null) label = FlxDestroyUtil.destroy(label);

    super.destroy();
  }

  override function set_x(v:Float):Float
  {
    super.set_x(v);

    if (label != null) label.x = x;

    return x;
  }

  override function set_y(v:Float):Float
  {
    super.set_y(v);

    if (label != null) label.y = y;

    return y;
  }
}

enum abstract FunkinHitboxControlSchemes(String) from String to String
{
  public var FourLanes = 'Four Lanes';
  public var DoubleThumbTriangle = 'Double Thumb Triangle';
  public var DoubleThumbSquare = 'Double Thumb Square';
  public var DoubleThumbDPad = 'Double Thumb DPad';
  public var Arrows = 'Arrows';
  public var VersusLanes = 'Versus Lanes';
}

/**
 * This class represents a zone with four buttons, designed to be easily customizable in layout.
 */
@:nullSafety
class FunkinHitbox extends FlxTypedSpriteGroup<FunkinHint>
{
  /**
   * A `FlxTypedSignal` that triggers every time a button is pressed.
   */
  public var onHintDown:FlxTypedSignal<FunkinHint->Void> = new FlxTypedSignal<FunkinHint->Void>();

  #if FEATURE_TOUCH_CONTROLS
  /**
   * Event driven touch input for gameplay, set by `PreciseInputHandler.initializeHitbox`.
   */
  public var touchInput:Null<funkin.touch.input.HitboxTouchInput> = null;
  #end

  /**
   * A `FlxTypedSignal` that triggers every time a button is released.
   */
  public var onHintUp:FlxTypedSignal<FunkinHint->Void> = new FlxTypedSignal<FunkinHint->Void>();

  /**
   * The list of tracked inputs for the hitbox.
   */
  var trackedInputs:Array<FlxActionInput> = [];

  public var effects:Bool = true;

  var ripples:Null<FlxRipple> = null;

  static inline var DPAD_TABLET_MM:Float = 46;
  static inline var ARROW_TABLET_MM:Float = 18;

  /**
   * How much to shrink a control that is `designSize` game pixels wide so it is about `targetMm` wide on a tablet.
   * On phones, and when the tablet is small enough, it stays 1.
   */
  public static function tabletScale(designSize:Float, targetMm:Float):Float
  {
    if (!funkin.util.system.DeviceUtil.isTablet || designSize <= 0) return 1;
    final wanted:Float = FlxG.screen.mmToGame(targetMm) / designSize;
    return Math.max(0.6, Math.min(1, wanted));
  }

  /**
   * Game pixels shown below the game when a tall screen is filled, so controls can sit at the real bottom.
   */
  public static function bottomOverscan():Float
  {
    return FullScreenScaleMode.tallOverscan;
  }

  /**
   * Creates a new `FunkinHitbox` object.
   */
  public function new(?schemeOverride:String,
    ?showGradint:Bool = true,
    ?directionsOverride:Array<NoteDirection>,
    ?colorsOverride:Array<FlxColor>):Void
  {
    super();

    final hintsColors:Array<FlxColor> = (
      colorsOverride == null
      || colorsOverride.length == 0
    ) ? [0xFFC34B9A, 0xFF00FFFF, 0xFF12FB06, 0xFFF9393F] : colorsOverride;
    final hintsNoteDirections:Array<NoteDirection> = (
      directionsOverride == null
      || directionsOverride.length == 0
    ) ? [NoteDirection.LEFT, NoteDirection.DOWN, NoteDirection.UP, NoteDirection.RIGHT] : directionsOverride;

    #if FEATURE_TOUCH_CONTROLS
    final controlsScheme:String = (schemeOverride == null || schemeOverride.length == 0) ? Preferences.controlsScheme : schemeOverride;

    switch (controlsScheme)
    {
      case FunkinHitboxControlSchemes.FourLanes:
        final hintWidth:Int = Math.floor(FlxG.width / hintsNoteDirections.length);
        final hintHeight:Int = FlxG.height;

        for (i in 0...hintsNoteDirections.length)
        {
          add(
            createHintFlatLane(
              i * hintWidth,
              0,
              hintsNoteDirections[i % hintsNoteDirections.length],
              hintWidth,
              hintHeight,
              hintsColors[i % hintsColors.length]
            )
          );
        }
      case FunkinHitboxControlSchemes.VersusLanes:
        final half:Int = Math.floor(FlxG.width / 2);
        final hintWidth:Int = Math.floor(half / hintsNoteDirections.length);
        for (side in 0...2)
        {
          for (i in 0...hintsNoteDirections.length)
          {
            final hint:FunkinHint = createHintFlatLane(side * half + i * hintWidth, 0, hintsNoteDirections[i], hintWidth, FlxG.height,
              hintsColors[i % hintsColors.length]);
            hint.player = side == 0 ? 2 : 1;
            add(hint);
          }
        }
      case FunkinHitboxControlSchemes.DoubleThumbTriangle:
        final screenHalf:Int = Math.floor(FlxG.width / 2);

        for (i in 0...2)
        {
          final xOffset:Int = (i == 1) ? screenHalf : 0;

          add(createHintTriangle(xOffset, 0, hintsNoteDirections[0], Math.floor(FlxG.width / 4), FlxG.height, hintsColors[0], showGradint));
          add(
            createHintTriangle(
              xOffset,
              FlxG.height / 2,
              hintsNoteDirections[1],
              Math.floor(FlxG.width / 2),
              Math.floor(FlxG.height / 2),
              hintsColors[1],
              showGradint
            )
          );
          add(createHintTriangle(xOffset, 0, hintsNoteDirections[2], Math.floor(FlxG.width / 2), Math.floor(FlxG.height / 2), hintsColors[2], showGradint));
          add(
            createHintTriangle(
              xOffset + Math.floor(FlxG.width / 4),
              0,
              hintsNoteDirections[3],
              Math.floor(FlxG.width / 4),
              FlxG.height,
              hintsColors[3],
              showGradint
            )
          );
        }
      case FunkinHitboxControlSchemes.DoubleThumbSquare:
        final screenHalf:Int = Math.floor(FlxG.width / 2);

        final hintWidth:Int = Math.floor((FlxG.width / hintsNoteDirections.length) / 2);
        final hintHeight:Int = FlxG.height;

        final boxWidth:Int = Math.floor(hintWidth * 2);
        final boxHeight:Int = Math.floor(hintHeight / 2);

        for (i in 0...2)
        {
          final xOffset:Int = (i == 1) ? screenHalf : 0;

          for (j in 0...hintsNoteDirections.length)
          {
            if (j == 1 || j == 2)
            {
              add(
                createHintLane(
                  xOffset + hintWidth,
                  (j == 1) ? boxHeight : 0,
                  hintsNoteDirections[j],
                  boxWidth,
                  boxHeight,
                  hintsColors[j % hintsColors.length],
                  false,
                  showGradint
                )
              );
            }
            else
            {
              add(
                createHintLane(
                  xOffset + (j == 0 ? 0 : hintWidth + boxWidth),
                  0,
                  hintsNoteDirections[j],
                  hintWidth,
                  hintHeight,
                  hintsColors[j % hintsColors.length],
                  false,
                  showGradint
                )
              );
            }
          }
        }
      case FunkinHitboxControlSchemes.DoubleThumbDPad:
        final tablet:Float = tabletScale((75 + 115) * 2, DPAD_TABLET_MM);
        final hintSize:Int = Math.round(75 * tablet);
        final outlineThickness:Int = 5;
        final hintsAngles:Array<Float> = [Math.PI, Math.PI / 2, Math.PI * 1.5, 0];
        final hintsZoneRadius:Int = Math.round(115 * tablet);
        final bottom:Float = FlxG.height + bottomOverscan();

        for (i in 0...2)
        {
          for (j in 0...hintsAngles.length)
          {
            final layout:Null<HitboxHintLayout> = HitboxLayout.hintAt(controlsScheme, i * hintsAngles.length + j);
            final radius:Float = layout != null ? hintSize * layout.scale : hintSize;
            final half:Float = radius + outlineThickness;
            var x:Float = ((i == 1) ? FlxG.width - (hintSize * 4) : hintSize * 2) + Math.cos(hintsAngles[j]) * hintsZoneRadius;
            var y:Float = (bottom - (hintSize * 3.75)) + Math.sin(hintsAngles[j]) * hintsZoneRadius;
            x = i == 0 ? x + FullScreenScaleMode.gameNotchSize.x : x - FullScreenScaleMode.gameNotchSize.x;
            if (layout != null)
            {
              x = layout.x - half;
              y = layout.y - half;
            }

            final hint:FunkinHint = createHintCircle(x, y, hintsNoteDirections[j % hintsNoteDirections.length], radius, outlineThickness,
              hintsColors[j % hintsColors.length]);
            hint.edgeTolerance = radius * 0.35;
            add(hint);
          }
        }
      case FunkinHitboxControlSchemes.Arrows:
        final hintWidth:Int = 146;
        final hintHeight:Int = 149;
        final tablet:Float = tabletScale(hintWidth, ARROW_TABLET_MM);
        final noteSpacing:Float = 80 * tablet;

        final xPos:Float = Math.floor((FlxG.width - (hintWidth * tablet + noteSpacing) * hintsNoteDirections.length) / 2);
        final yPos:Float = Math.floor(FlxG.height + bottomOverscan() - hintHeight * tablet * 2 - 24);

        for (i in 0...hintsNoteDirections.length)
        {
          final layout:Null<HitboxHintLayout> = HitboxLayout.hintAt(controlsScheme, i);
          final scale:Float = layout != null ? layout.scale : tablet;
          final width:Int = Math.round(hintWidth * scale);
          final height:Int = Math.round(hintHeight * scale);
          final x:Float = layout != null ? layout.x - width / 2 : xPos + i * (hintWidth * tablet + noteSpacing);
          final y:Float = layout != null ? layout.y - height / 2 : yPos;

          final hint:FunkinHint = createHintTransparentNote(x, y, hintsNoteDirections[i % hintsNoteDirections.length], width, height);
          if (scale != 1)
          {
            hint.scale.set(scale, scale);
            hint.setSize(width, height);
            hint.centerOffsets();
            hint.centerOrigin();
          }
          hint.tint = hintsColors[i % hintsColors.length];
          hint.edgeTolerance = Math.min(width, height) * 0.2;
          add(hint);
        }
    }
    #end

    #if mobile
    if (schemeOverride == null && Preferences.invisibleHitbox)
    {
      forEach((hint:FunkinHint) -> hint.invisible = true);
    }
    #end

    scrollFactor.set();

    effects = Preferences.hitboxEffects;

    ControlsHandler.setupHitbox(PlayerSettings.player1.controls, this, trackedInputs);
  }

  public function getFirstHintByDirection(direction:NoteDirection):Null<FunkinHint>
  {
    var result:Null<FunkinHint> = null;
    forEachOfType(FunkinHint, function(hint:FunkinHint):Void
    {
      @:privateAccess
      if (hint.noteDirection == direction) result = hint;
    });

    return result;
  }

  /**
   * Creates a new `FunkinHint` lane button along side a graphic label with specified properties.
   *
   * @param x The x position of the button.
   * @param y The y position of the button.
   * @param noteDirection The direction of the note the button represents (e.g. left, right).
   * @param width The width of the button.
   * @param height The height of the button.
   * @param id The ID of the button.
   * @param color The color of the button.
   * @return A new `FunkinHint` object.
   */
  function createHintLane(x:Float,
    y:Float,
    noteDirection:NoteDirection,
    width:Int,
    height:Int,
    color:FlxColor = 0xFFFFFFFF,
    label:Bool = true,
    gradient:Bool = true):FunkinHint
  {
    final hint:FunkinHint = new FunkinHint(x, y, noteDirection, label ? createHintLaneLabelGraphic(width, height, Math.floor(height * 0.035), color) : null);
    hint.tint = color;
    hint.loadGraphic(createHintLaneGraphic(width, height, color, gradient));
    hint.onDown.add(onHintDown.dispatch.bind(hint));
    hint.onUp.add(onHintUp.dispatch.bind(hint));
    hint.onOut.add(onHintUp.dispatch.bind(hint));
    hint.initTween(INVISIBLE_TILL_PRESS);
    return hint;
  }

  /**
   * Creates a new `FunkinHint` triangle button with specified properties.
   *
   * @param x The x position of the triangle button.
   * @param y The y position of the triangle button.
   * @param noteDirection The direction of the note the button represents (e.g. left, right).
   * @param size The size of the triangle (base length).
   * @param upright A boolean indicating if the triangle is upright (true) or inverted (false).
   * @param id The unique ID of the triangle button.
   * @param color The color of the triangle button (default is white).
   * @return A new `FunkinHint` triangle object.
   */
  function createHintTriangle(x:Float,
    y:Float,
    noteDirection:NoteDirection,
    width:Int,
    height:Int,
    color:FlxColor = 0xFFFFFFFF,
    gradient:Bool = true):FunkinHint
  {
    final hint:FunkinHint = new FunkinHint(x, y, noteDirection, null);
    hint.tint = color;
    hint.loadGraphic(createHintTriangleGraphic(width, height, noteDirection, color, gradient));
    hint.onDown.add(onHintDown.dispatch.bind(hint));
    hint.onUp.add(onHintUp.dispatch.bind(hint));
    hint.onOut.add(onHintUp.dispatch.bind(hint));
    hint.initTween(INVISIBLE_TILL_PRESS);
    hint.polygon = getTriangleVertices(width, height, noteDirection);
    return hint;
  }

  /**
   * Creates a new `FunkinHint` circular button with specified properties.
   *
   * @param x The x position of the circular button.
   * @param y The y position of the circular button.
   * @param noteDirection The direction of the note the button represents (e.g., left, right).
   * @param radius The radius of the circular button.
   * @param outlineThickness The thickness of the outline for the circle.
   * @param color The color of the circular button (default is white).
   * @return A new `FunkinHint` circular object.
   */
  function createHintCircle(x:Float, y:Float, noteDirection:NoteDirection, radius:Float, outlineThickness:Int, color:FlxColor = 0xFFFFFFFF):FunkinHint
  {
    final hint:FunkinHint = new FunkinHint(x, y, noteDirection, null);
    hint.tint = color;
    hint.loadGraphic(createHintCircleGraphic(radius, outlineThickness, color));
    hint.limitToBounds = false;
    hint.radius = radius;
    hint.onDown.add(onHintDown.dispatch.bind(hint));
    hint.onUp.add(onHintUp.dispatch.bind(hint));
    hint.onOut.add(onHintUp.dispatch.bind(hint));
    hint.initTween(VISIBLE_TILL_PRESS);
    return hint;
  }

  /**
   * Creates a new `FunkinHint` representing a transparent note corresponding to the note from the scene.
   * @param x The x position of the button.
   * @param y The y position of the button.
   * @param noteDirection The direction of the note the button represents (e.g. left, right).
   * @param width The width of the button.
   * @param height The height of the button.
   * @return A new `FunkinHint` object.
   */
  function createHintTransparentNote(x:Float, y:Float, noteDirection:NoteDirection, width:Int, height:Int):FunkinHint
  {
    final hint:FunkinHint = new FunkinHint(x, y, noteDirection, null);
    hint.alpha = 0;
    hint.setSize(width, height);
    hint.onDown.add(onHintDown.dispatch.bind(hint));
    hint.onUp.add(onHintUp.dispatch.bind(hint));
    hint.onOut.add(onHintUp.dispatch.bind(hint));

    var noteStyle:NoteStyle = NoteStyleRegistry.instance.fetchDefault();
    @:privateAccess
    @:nullSafety(Off)
    {
      hint.frames = funkin.assets.Assets.getSparrowAtlas(noteStyle.getStrumlineAssetPath());
      FlxAnimationUtil.addAtlasAnimations(hint, noteStyle.getStrumlineAnimationData(noteDirection));
    }

    hint.animation.play('static', true);

    hint.onDown.add(() ->
    {
      hint.animation.play('press', true);
      hint.centerOrigin();
      hint.centerOffsets();
    });

    hint.onUp.add(() ->
    {
      hint.animation.play('static', true);
      hint.centerOrigin();
      hint.centerOffsets();
    });

    hint.onOut.add(() ->
    {
      hint.animation.play('static', true);
      hint.centerOrigin();
      hint.centerOffsets();
    });

    hint.centerOffsets();
    hint.centerOrigin();

    return hint;
  }

  /**
   * Creates a lane graphic for a hint button.
   *
   * @param width The width of the graphic.
   * @param height The height of the graphic.
   * @param baseColor The base color of the graphic.
   * @return A `FlxGraphic` object representing the button graphic.
   */
  function createHintFlatLane(x:Float, y:Float, noteDirection:NoteDirection, width:Int, height:Int, color:FlxColor):FunkinHint
  {
    final hint:FunkinHint = new FunkinHint(x, y, noteDirection, null);
    hint.tint = color;
    hint.loadGraphic(createHintFlatLaneGraphic(width, height, color));
    hint.onDown.add(onHintDown.dispatch.bind(hint));
    hint.onUp.add(onHintUp.dispatch.bind(hint));
    hint.onOut.add(onHintUp.dispatch.bind(hint));
    hint.onDown.add(() -> hint.alpha = FLAT_LANE_PRESSED_ALPHA);
    hint.onUp.add(() -> hint.alpha = FLAT_LANE_IDLE_ALPHA);
    hint.onOut.add(() -> hint.alpha = FLAT_LANE_IDLE_ALPHA);
    hint.alpha = FLAT_LANE_IDLE_ALPHA;
    return hint;
  }

  static final FLAT_LANE_PRESSED_ALPHA:Float = 0.3;

  static final FLAT_LANE_IDLE_ALPHA:Float = 0.00001;

  static final FLAT_LANE_BORDER:Int = 4;

  function createHintFlatLaneGraphic(width:Int, height:Int, color:FlxColor):FlxGraphic
  {
    final graphicData:BitmapData = new BitmapData(width, height, true, 0xFF000000);
    graphicData.fillRect(new openfl.geom.Rectangle(FLAT_LANE_BORDER, FLAT_LANE_BORDER, width - FLAT_LANE_BORDER * 2, height - FLAT_LANE_BORDER * 2), color | 0xFF000000);
    return FlxGraphic.fromBitmapData(graphicData, false, null, false);
  }

  function createHintLaneGraphic(width:Int,
    height:Int,
    baseColor:FlxColor = 0xFFFFFFFF,
    gradient:Bool = true):FlxGraphic
  {
    final shape:Shape = new Shape();

    if (gradient)
    {
      final matrix:Matrix = new Matrix();
      matrix.createGradientBox(width, height, 0, 0, 0);
      shape.graphics.beginGradientFill(RADIAL, [baseColor.rgb, baseColor.rgb], [0, baseColor.alphaFloat], [60, 255], matrix, PAD, RGB, 0);
    }
    else
    {
      shape.graphics.beginFill(baseColor.rgb, baseColor.alphaFloat);
    }

    shape.graphics.drawRect(0, 0, width, height);
    shape.graphics.endFill();

    final graphicData:BitmapData = new BitmapData(width, height, true, 0);
    graphicData.draw(shape, true);
    return FlxGraphic.fromBitmapData(graphicData, false, null, false);
  }

  function createHintLaneLabelGraphic(width:Int, height:Int, labelHeight:Int, baseColor:FlxColor = 0xFFFFFFFF):FlxGraphic
  {
    final shape:Shape = new Shape();
    shape.graphics.beginFill(0, 0);
    shape.graphics.drawRect(0, 0, width, height);
    shape.graphics.endFill();

    final matrix:Matrix = new Matrix();
    matrix.createGradientBox(width, labelHeight, Math.PI / 2, 0, 0);
    shape.graphics.beginGradientFill(LINEAR, [baseColor.rgb, baseColor.rgb], [baseColor.alphaFloat, 0], [0, 255], matrix);
    shape.graphics.drawRect(0, 0, width, labelHeight);
    shape.graphics.endFill();

    final matrix:Matrix = new Matrix();
    matrix.createGradientBox(width, labelHeight, Math.PI / 2, 0, height - labelHeight);
    shape.graphics.beginGradientFill(LINEAR, [baseColor.rgb, baseColor.rgb], [0, baseColor.alphaFloat], [0, 255], matrix);
    shape.graphics.drawRect(0, height - labelHeight, width, labelHeight);
    shape.graphics.endFill();

    final graphicData:BitmapData = new BitmapData(width, height, true, 0);
    graphicData.draw(shape, true);
    return FlxGraphic.fromBitmapData(graphicData, false, null, false);
  }

  /**
   * Creates a triangle graphic for a hint button.
   *
   * @param size The base length of the triangle.
   * @param upright A boolean indicating if the triangle is upright (true) or inverted (false).
   * @param baseColor The base color of the triangle graphic (default is white).
   * @return A `FlxGraphic` object representing the triangle button graphic.
   */
  function createHintTriangleGraphic(width:Int,
    height:Int,
    facing:NoteDirection,
    baseColor:FlxColor = 0xFFFFFFFF,
    gradient:Bool = true):FlxGraphic
  {
    final shape:Shape = new Shape();

    if (gradient)
    {
      final matrix:Matrix = new Matrix();
      matrix.createGradientBox(width, height, 0, 0, 0);
      shape.graphics.beginGradientFill(RADIAL, [baseColor.rgb, baseColor.rgb], [0, baseColor.alphaFloat], [60, 255], matrix, PAD, RGB, 0);
    }
    else
    {
      shape.graphics.beginFill(baseColor.rgb, baseColor.alphaFloat);
    }

    shape.graphics.drawRect(width / 2, height / 2, width / 2, height / 2);
    shape.graphics.drawTriangles(Vector.ofArray(getTriangleVertices(width, height, facing)), Vector.ofArray([0, 1, 2]));
    shape.graphics.endFill();

    final graphicData:BitmapData = new BitmapData(width, height, true, 0);
    graphicData.draw(shape, true);
    return FlxGraphic.fromBitmapData(graphicData, false, null, false);
  }

  /**
   * Creates a circular graphic for a hint button.
   *
   * @param radius The radius of the circle.
   * @param baseColor The base color of the circle graphic (default is white).
   * @param outlineThickness The thickness of the outline for the circle.
   * @return A `FlxGraphic` object representing the circular button graphic.
   */
  function createHintCircleGraphic(radius:Float, outlineThickness:Int, baseColor:FlxColor = 0xFFFFFFFF):FlxGraphic
  {
    var brightColor:FlxColor = baseColor;
    brightColor.brightness += 0.6;

    if (baseColor.brightness >= 0.75) baseColor.alphaFloat -= baseColor.brightness * 0.35;

    final shape:Shape = new Shape();
    shape.graphics.beginFill(baseColor.rgb, baseColor.alphaFloat);
    shape.graphics.lineStyle(outlineThickness, brightColor.rgb, brightColor.alpha);
    shape.graphics.drawCircle(radius, radius, radius);
    shape.graphics.endFill();

    final matrix:Matrix = new Matrix();
    matrix.translate(outlineThickness, outlineThickness);

    final graphicData:BitmapData = new BitmapData(Math.floor((radius + outlineThickness) * 2), Math.floor((radius + outlineThickness) * 2), true, 0);
    graphicData.draw(shape, matrix, true);
    return FlxGraphic.fromBitmapData(graphicData, false, null, false);
  }

  /**
   * Сalculates vertices in a given direction
   * @param width width of triangle
   * @param height height of triangle
   * @param facing The side the triangle faces
   * @return array of vertices
   */
  function getTriangleVertices(width:Int, height:Int, facing:NoteDirection):Array<Float>
  {
    if (facing == UP) facing = DOWN;
    else if (facing == DOWN) facing = UP;

    return switch (facing)
    {
      case UP:
        [
          width / 2,
          0,
          0,
          height,
          width,
          height
        ];
      case DOWN:
        [
          0,
          0,
          width,
          0,
          width / 2,
          height
        ];
      case LEFT:
        [
          0,
          0,
          width,
          height / 2,
          0,
          height
        ];
      case RIGHT:
        [
          width,
          0,
          0,
          height / 2,
          width,
          height
        ];
    }
  }

  public function showFeedback(hint:FunkinHint, x:Float, y:Float):Void
  {
    if (!effects || hint.invisible || hint.hiddenByController || !visible) return;
    var group:Null<FlxRipple> = ripples;
    if (group == null)
    {
      group = new FlxRipple(16);
      group.ease = FlxEase.quartOut;
      ripples = group;
    }
    final size:Float = Math.max(48, Math.min(140, Math.min(hint.width, hint.height) * 0.45));
    final ring:FlxSprite = group.ripple(x, y, hint.tint, size, 5, 0.32, 0.25);
    ring.cameras = hint.cameras;
    ring.blend = openfl.display.BlendMode.ADD;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    final group:Null<FlxRipple> = ripples;
    if (group != null && group.countLiving() > 0) group.update(elapsed);
  }

  override public function draw():Void
  {
    super.draw();
    final group:Null<FlxRipple> = ripples;
    if (group != null && visible && group.countLiving() > 0) group.draw();
  }

  /**
   * Cleans up memory used by the `FunkinHitbox`.
   */
  override public function destroy():Void
  {
    ripples = FlxDestroyUtil.destroy(ripples);
    if (trackedInputs != null && trackedInputs.length > 0) ControlsHandler.removeCachedInput(PlayerSettings.player1.controls, trackedInputs);
    #if FEATURE_TOUCH_CONTROLS
    touchInput?.dispose();
    touchInput = null;
    #end

    FlxDestroyUtil.destroy(onHintDown);
    FlxDestroyUtil.destroy(onHintUp);

    super.destroy();
  }
}
