package funkin.ui.haxeui.components.editors.code;

#if FEATURE_HAXEUI
import flixel.FlxSprite;
import flixel.text.FlxInputText;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.ui.haxeui.components.editors.code.CodeHighlighter;
import haxe.ui.components.TextArea;
import haxe.ui.containers.Box;
import haxe.ui.containers.HBox;

typedef CodeSnapshot =
{
  var text:String;
  var caret:Int;
  var typing:Bool;
}

@:access(haxe.ui.core.Component)
class CodeArea extends HBox
{
  public static final FONT:String = 'assets/ui/fonts/Inconsolata Medium.ttf';

  static final MAX_HISTORY:Int = 200;

  static final ERROR_NUMBER:FlxTextFormat = new FlxTextFormat(0xFFFF7A7A);

  static final CURRENT_NUMBER:FlxTextFormat = new FlxTextFormat(0xFFE5E7EB);

  static final TYPING_PAUSE:Float = 0.8;

  public var code(get, set):String;

  public var tokenizer:Null<String->Array<CodeToken>> = null;

  public var indentation:String = '  ';

  public var onCodeChange:Null<Void->Void> = null;

  public var fontSize(default, set):Int = 14;

  public var area(default, null):TextArea;

  public var caretLine(default, null):Int = 1;

  public var caretColumn(default, null):Int = 1;

  public var canUndo(get, never):Bool;

  public var canRedo(get, never):Bool;

  var gutter:Box;

  var numbers:Null<FlxText> = null;

  var lineBar:Null<FlxSprite> = null;

  final errorBars:Array<FlxSprite> = [];

  final errorLines:Map<Int, Bool> = [];

  var tokens:Array<CodeToken> = [];

  var lineStarts:Array<Int> = [0];

  var knownText:Null<String> = null;

  var history:Array<CodeSnapshot> = [{text: '', caret: 0, typing: false}];

  var historyIndex:Int = 0;

  var lastEdit:Float = 0;

  var changing:Bool = false;

  var paintedScroll:Int = -1;

  var paintedLines:Int = -1;

  var paintedCaret:Int = -1;

  var paintedText:Null<String> = null;

  var errorsDirty:Bool = false;

  var lastCaret:Int = 0;

  var prepared:Bool = false;

  var usesTabs:Bool = false;

  public function new()
  {
    super();
    customStyle.horizontalSpacing = 0;

    gutter = new Box();
    gutter.width = 44;
    gutter.percentHeight = 100;
    gutter.customStyle.backgroundColor = 0x1A1C21;
    addComponent(gutter);

    area = new TextArea();
    area.percentWidth = 100;
    area.percentHeight = 100;
    area.wrap = false;
    area.customStyle.fontName = FONT;
    area.customStyle.fontSize = fontSize;
    area.customStyle.fontBold = false;
    area.customStyle.color = CodeHighlighter.TEXT_COLOR & 0xFFFFFF;
    area.customStyle.backgroundColor = 0x22252B;
    area.customStyle.borderSize = 0;
    area.onChange = _ -> onAreaChange();
    addComponent(area);
  }

  public function getField():Null<FlxInputText>
  {
    if (area == null || !area.hasTextInput()) return null;
    return area.getTextInput().field;
  }

  public function hasFocus():Bool
  {
    final field:Null<FlxInputText> = getField();
    return field != null && field.hasFocus;
  }

  function clean(value:Null<String>):String
  {
    final text:String = StringTools.replace(value ?? '', '\r\n', '\n');
    usesTabs = text.contains('\t');
    return StringTools.replace(text, '\t', indentation);
  }

  public function getSavedCode():String
  {
    if (!usesTabs) return code;
    return [for (line in code.split('\n')) tabbed(line)].join('\n');
  }

  function tabbed(line:String):String
  {
    var start:Int = 0;
    while (line.substr(start, indentation.length) == indentation) start += indentation.length;
    return StringTools.rpad('', '\t', Std.int(start / indentation.length)) + line.substr(start);
  }

  function get_code():String
  {
    return area.text ?? '';
  }

  function set_code(value:String):String
  {
    final text:String = clean(value);
    setText(text, 0);
    history = [{text: text, caret: 0, typing: false}];
    historyIndex = 0;
    setErrors([]);
    return text;
  }

  public function replaceCode(value:String):Void
  {
    final text:String = clean(value);
    if (text == code) return;
    setText(text, 0);
    pushHistory(text, 0, false);
    setErrors([]);
  }

  function setText(text:String, caret:Int):Void
  {
    changing = true;
    area.text = text;
    final field:Null<FlxInputText> = getField();
    if (field != null)
    {
      field.text = text;
      field.setSelection(caret, caret);
      if (caret == 0) field.scrollV = 1;
      lastCaret = caret;
    }
    changing = false;
  }

  function set_fontSize(value:Int):Int
  {
    fontSize = Std.int(Math.max(9, Math.min(32, value)));
    if (area != null)
    {
      area.customStyle.fontSize = fontSize;
      area.invalidateComponentStyle();
      if (numbers != null) numbers.size = fontSize;
      paintedScroll = -1;
    }
    return fontSize;
  }

  function get_canUndo():Bool
  {
    return historyIndex > 0;
  }

  function get_canRedo():Bool
  {
    return historyIndex < history.length - 1;
  }

  public function undo():Void
  {
    if (canUndo) restore(historyIndex - 1);
  }

  public function redo():Void
  {
    if (canRedo) restore(historyIndex + 1);
  }

  function restore(index:Int):Void
  {
    historyIndex = index;
    final entry:CodeSnapshot = history[index];
    final field:Null<FlxInputText> = getField();
    final scroll:Int = field != null ? field.scrollV : 1;
    setText(entry.text, Std.int(Math.min(entry.caret, entry.text.length)));
    if (field != null) field.scrollV = scroll;
    lastEdit = 0;
    if (onCodeChange != null) onCodeChange();
  }

  function pushHistory(text:String, caret:Int, typing:Bool):Void
  {
    final now:Float = haxe.Timer.stamp();
    final top:CodeSnapshot = history[historyIndex];
    if (historyIndex < history.length - 1) history.resize(historyIndex + 1);
    if (typing && top.typing && now - lastEdit < TYPING_PAUSE) history[historyIndex] = {text: text, caret: caret, typing: true};
    else
    {
      history.push({text: text, caret: caret, typing: typing});
      if (history.length > MAX_HISTORY) history.shift();
      historyIndex = history.length - 1;
    }
    lastEdit = now;
  }

  function onAreaChange():Void
  {
    if (changing) return;
    final field:Null<FlxInputText> = getField();
    if (field == null) return;
    final previous:String = history[historyIndex].text;
    var text:String = field.text;
    if (text == previous) return;

    final caret:Int = field.caretIndex;
    if (text.length == previous.length + 1 && caret > 0 && text.charAt(caret - 1) == '\n')
    {
      final indent:String = indentAfter(text, caret - 1);
      if (indent.length > 0)
      {
        changing = true;
        field.replaceSelectedText(indent);
        changing = false;
        text = field.text;
        area.text = text;
      }
    }
    pushHistory(text, field.caretIndex, Math.abs(text.length - previous.length) <= 1);
    if (onCodeChange != null) onCodeChange();
  }

  function indentAfter(text:String, newLine:Int):String
  {
    final start:Int = newLine == 0 ? 0 : text.lastIndexOf('\n', newLine - 1) + 1;
    final line:String = text.substring(start, newLine);
    var end:Int = 0;
    while (end < line.length && (line.charAt(end) == ' ' || line.charAt(end) == '\t')) end++;
    final indent:String = line.substr(0, end);
    return StringTools.rtrim(line).endsWith('{') ? indent + indentation : indent;
  }

  public function insertText(text:String):Void
  {
    final field:Null<FlxInputText> = getField();
    if (field == null) return;
    changing = true;
    field.replaceSelectedText(StringTools.replace(StringTools.replace(text, '\r\n', '\n'), '\t', indentation));
    area.text = field.text;
    changing = false;
    pushHistory(field.text, field.caretIndex, false);
    if (onCodeChange != null) onCodeChange();
  }

  public function toggleComment(marker:String = '//'):Void
  {
    final field:Null<FlxInputText> = getField();
    if (field == null) return;
    indexText();
    final first:Int = lineOf(Std.int(Math.max(0, field.selectionBeginIndex)));
    var last:Int = lineOf(Std.int(Math.max(0, field.selectionEndIndex)));
    if (last > first && field.selectionEndIndex == lineStarts[last - 1]) last--;
    final lines:Array<String> = field.text.split('\n');
    var commented:Bool = true;
    for (i in first - 1...last)
      if (StringTools.trim(lines[i]).length > 0 && !StringTools.ltrim(lines[i]).startsWith(marker)) commented = false;
    for (i in first - 1...last)
    {
      final line:String = lines[i];
      if (StringTools.trim(line).length == 0) continue;
      final at:Int = line.length - StringTools.ltrim(line).length;
      if (commented)
      {
        var rest:String = line.substr(at + marker.length);
        if (rest.startsWith(' ')) rest = rest.substr(1);
        lines[i] = line.substr(0, at) + rest;
      }
      else
        lines[i] = line.substr(0, at) + marker + ' ' + line.substr(at);
    }
    final text:String = lines.join('\n');
    final scroll:Int = field.scrollV;
    var caret:Int = 0;
    for (i in 0...last) caret += lines[i].length + 1;
    caret = Std.int(Math.min(caret - 1, text.length));
    setText(text, caret);
    field.scrollV = scroll;
    pushHistory(text, caret, false);
    if (onCodeChange != null) onCodeChange();
  }

  public function goToLine(line:Int):Void
  {
    final field:Null<FlxInputText> = getField();
    if (field == null) return;
    indexText();
    final target:Int = Std.int(Math.max(1, Math.min(line, lineStarts.length)));
    var caret:Int = lineStarts[target - 1];
    final text:String = field.text;
    while (caret < text.length && (text.charAt(caret) == ' ' || text.charAt(caret) == '\t')) caret++;
    field.startFocus();
    field.setSelection(caret, caret);
    lastCaret = caret;
    field.scrollV = Std.int(Math.max(1, Math.min(target - Std.int(visibleLines(field) / 2), field.maxScrollV)));
    field.onScrollChange.dispatch(field.scrollH, field.scrollV);
  }

  public function setErrors(lines:Array<Int>):Void
  {
    errorLines.clear();
    for (line in lines) errorLines.set(line, true);
    errorsDirty = true;
  }

  function indexText():Void
  {
    final field:Null<FlxInputText> = getField();
    final text:String = field != null ? field.text : code;
    if (text == knownText) return;
    knownText = text;
    lineStarts = [0];
    var at:Int = text.indexOf('\n');
    while (at >= 0)
    {
      lineStarts.push(at + 1);
      at = text.indexOf('\n', at + 1);
    }
    tokens = tokenizer != null ? tokenizer(text) : [];
  }

  function lineOf(index:Int):Int
  {
    var low:Int = 0;
    var high:Int = lineStarts.length - 1;
    while (low < high)
    {
      final middle:Int = (low + high + 1) >> 1;
      if (lineStarts[middle] <= index) low = middle;
      else
        high = middle - 1;
    }
    return low + 1;
  }

  function lineHeight(field:FlxInputText):Float
  {
    final lines:Int = field.textField.numLines;
    return lines <= 0 ? fontSize + 2 : Math.max(4, field.textField.getLineMetrics(0).height);
  }

  function visibleLines(field:FlxInputText):Int
  {
    return Std.int(Math.max(1, Math.floor((field.height - 4) / lineHeight(field))));
  }

  public function tick(elapsed:Float):Void
  {
    final field:Null<FlxInputText> = getField();
    if (field == null || hidden || field.height <= 4) return;
    field.dragToScroll = HaxeUITouch.enabled || HaxeUITouch.touchSized;
    if (!prepared)
    {
      prepared = true;
      field.selectionColor = 0xFF3D5A8C;
    }

    if (field.hasFocus) updateKeys();
    indexText();

    final caret:Int = field.caretIndex;
    if (caret >= 0) lastCaret = caret;
    lastCaret = Std.int(Math.min(lastCaret, field.text.length));
    caretLine = lineOf(lastCaret);
    caretColumn = lastCaret - lineStarts[caretLine - 1] + 1;

    final visible:Int = visibleLines(field);
    final scroll:Int = field.scrollV;
    if (paintedScroll != scroll || paintedLines != visible || paintedText != knownText || paintedCaret != caretLine || errorsDirty)
    {
      paintColors(field, scroll, visible);
      paintNumbers(field, scroll, visible);
      paintedScroll = scroll;
      paintedLines = visible;
      paintedText = knownText;
      paintedCaret = caretLine;
      errorsDirty = false;
    }
    placeBars(field, scroll, visible);
  }

  function updateKeys():Void
  {
    #if FLX_KEYBOARD
    final command:Bool = FlxG.keys.pressed.CONTROL #if mac || FlxG.keys.pressed.WINDOWS #end;
    if (command && FlxG.keys.justPressed.Z)
    {
      if (FlxG.keys.pressed.SHIFT) redo();
      else
        undo();
    }
    else if (command && FlxG.keys.justPressed.Y) redo();
    else if (command && FlxG.keys.justPressed.SLASH) toggleComment();
    else if (!command && FlxG.keys.justPressed.TAB) insertText(indentation);
    #end
  }

  static final formats:Array<FlxTextFormat> = [];

  static function formatFor(kind:CodeTokenKind):FlxTextFormat
  {
    if (formats.length == 0) for (color in CodeHighlighter.COLORS) formats.push(new FlxTextFormat(color));
    return formats[kind];
  }

  function paintColors(field:FlxInputText, scroll:Int, visible:Int):Void
  {
    final from:Int = lineStarts[Std.int(Math.min(scroll - 1, lineStarts.length - 1))];
    final lastLine:Int = scroll + visible;
    final to:Int = lastLine < lineStarts.length ? lineStarts[lastLine] : field.text.length;
    final kinds:Array<FlxTextFormat> = [];
    final ranges:Array<Int> = [];
    for (token in tokens)
    {
      if (token.end <= from) continue;
      if (token.start >= to) break;
      kinds.push(formatFor(token.kind));
      ranges.push(token.start);
      ranges.push(token.end);
    }
    field.setFormats(kinds, ranges);
  }

  function paintNumbers(field:FlxInputText, scroll:Int, visible:Int):Void
  {
    if (numbers == null)
    {
      numbers = new FlxText(0, 0, 0, '', fontSize);
      numbers.font = field.font;
      numbers.alignment = RIGHT;
      numbers.color = 0xFF6B7280;
      numbers.active = false;
      gutter.add(numbers);
    }
    final label:FlxText = numbers;
    label.font = field.font;
    label.size = field.size;
    final lines:Array<String> = [];
    final kinds:Array<FlxTextFormat> = [];
    final ranges:Array<Int> = [];
    var at:Int = 0;
    for (line in scroll...scroll + visible)
    {
      if (line > lineStarts.length) break;
      final text:String = Std.string(line);
      if (errorLines.exists(line) || line == caretLine)
      {
        kinds.push(errorLines.exists(line) ? ERROR_NUMBER : CURRENT_NUMBER);
        ranges.push(at);
        ranges.push(at + text.length);
      }
      lines.push(text);
      at += text.length + 1;
    }
    label.fieldWidth = gutter.width * haxe.ui.Toolkit.scaleX - 8;
    label.text = lines.join('\n');
    label.setFormats(kinds, ranges);
  }

  function placeBars(field:FlxInputText, scroll:Int, visible:Int):Void
  {
    final height:Float = lineHeight(field);
    if (numbers != null) numbers.setPosition(gutter.screenLeft * haxe.ui.Toolkit.scaleX, field.y);

    if (lineBar == null)
    {
      lineBar = makeBar(0xFFFFFFFF, 0.05);
      area.add(lineBar);
    }
    placeBar(lineBar, field, caretLine, scroll, visible, height, field.hasFocus);

    var used:Int = 0;
    for (line in errorLines.keys())
    {
      if (used >= errorBars.length)
      {
        final bar:FlxSprite = makeBar(0xFFFF4D4D, 0.18);
        errorBars.push(bar);
        area.add(bar);
      }
      placeBar(errorBars[used], field, line, scroll, visible, height, true);
      used++;
    }
    for (i in used...errorBars.length) errorBars[i].visible = false;
  }

  function makeBar(color:FlxColor, alpha:Float):FlxSprite
  {
    final bar:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
    bar.color = color;
    bar.alpha = alpha;
    bar.active = false;
    bar.origin.set(0, 0);
    return bar;
  }

  function placeBar(bar:FlxSprite, field:FlxInputText, line:Int, scroll:Int, visible:Int, height:Float, shown:Bool):Void
  {
    bar.visible = shown && line >= scroll && line < scroll + visible;
    if (!bar.visible) return;
    bar.scale.set(Math.max(1, field.width), height);
    bar.setPosition(field.x, field.y + 2 + (line - scroll) * height);
  }
}
#end
