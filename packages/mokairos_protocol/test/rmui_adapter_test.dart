// 测试直接引用分配模块，公共导出由维护者集成。
// ignore_for_file: avoid_relative_lib_imports

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';

import '../lib/src/adapters/rmui_adapter.dart';
import '../lib/src/protocol/models.dart';

RmuiImportResult _v2(
  Map<String, Object?> data, [
  String selected = 'default',
]) => importRmuiJson(
  jsonEncode({'version': 2, 'data': data, 'selected': selected}),
);

void main() {
  test('电池样例保留数值、文字、分组与左下角坐标', () async {
    final library = await Isolate.resolvePackageUri(
      Uri.parse('package:mokairos_protocol/mokairos_protocol.dart'),
    );
    final fixture = File.fromUri(
      library!.resolve('../test/fixtures/battery.rmui'),
    );
    final result = importRmuiJson(
      await fixture.readAsString(),
      projectName: '电量',
    );
    final frame = result.document.frames.single;
    expect(result.warnings, isEmpty);
    expect(result.document.name, '电量');
    expect(result.document.activeFrameId, frame.id);
    expect(frame.groups.map((g) => g.name), ['BatteryValue', 'Battery']);
    expect(frame.graphics.map((g) => g.figureName).toSet(), hasLength(4));
    final percent = frame.graphics.whereType<IntGraphic>().single;
    expect(
      (
        percent.varKey,
        percent.value,
        percent.y,
        percent.color,
        percent.dynamic,
      ),
      ('battery_percent', 100, 370, 1, true),
    );
    expect(percent.groupId, frame.groups.first.id);
    expect(
      frame.graphics.whereType<TextGraphic>().single.text,
      'BATTERY     %',
    );
    final rect = frame.graphics.whereType<RectGraphic>().single;
    expect(
      (rect.startX, rect.startY, rect.endX, rect.endY, rect.lineWidth),
      (1500, 380, 1810, 400, 2),
    );
    final line = frame.graphics.whereType<LineGraphic>().single;
    expect(
      (line.startY, line.endY, line.lineWidth, line.color),
      (386, 386, 10, 2),
    );
  });

  test('v1 字典中跳过未知类型，保留其余图元并按 JS 规则取整', () {
    final result = importRmuiJson(
      '{"version":1,"a":{"type":"Other"},"b":{"type":"UiNumber","number":-2.5,"color":"BLUE"}}',
    );
    expect(result.warnings, ['已跳过不支持的图元类型：Other']);
    final frame = result.document.frames.single;
    expect(frame.name, 'default');
    final value = frame.graphics.single as IntGraphic;
    expect((value.value, value.color), (-2, 0));
  });

  test('临时画面 g 可独立或替换空 default，并保留活动画面', () {
    final objects = {
      '1': {'type': 'UiRound', 'r': 12},
    };
    for (final data in [
      {'g': objects},
      {'other': {}, 'default': {}, 'g': objects},
    ]) {
      final doc = _v2(data, 'g').document;
      final frame = doc.frames.singleWhere((f) => f.name == 'default');
      expect(doc.frames.any((f) => f.name == 'g'), isFalse);
      expect(doc.activeFrameId, frame.id);
      expect((frame.graphics.single as CircleGraphic).radius, 12);
    }
    final doc = _v2({'default': objects, 'g': objects}, 'g').document;
    expect(doc.frames.last.name, 'g');
    expect(doc.activeFrameId, doc.frames.last.id);
  });

  test('八类图元导出为规范化 v2，往返保留几何字段与活动画面', () {
    final objects = {
      '1': {'type': 'UiLine', 'x': 2, 'y': 3, 'x2': 19, 'y2': 23},
      '2': {'type': 'UiRect', 'width': 42, 'height': 17},
      '3': {'type': 'UiRound', 'r': 25},
      '4': {'type': 'UiEllipse', 'rx': 5, 'ry': 7},
      '5': {
        'type': 'UiArc',
        'rx': 9,
        'ry': 6,
        'startAngle': 310,
        'endAngle': 10,
      },
      '6': {'type': 'UiFloat', 'float': -1.25},
      '7': {'type': 'UiNumber', 'number': 10},
      '8': {'type': 'UiText', 'text': '电池', 'fontSize': 19},
    };
    final doc = _v2({'empty': {}, 'telemetry': objects}, 'telemetry').document;
    final output = exportToRmuiJson(doc);
    final raw = jsonDecode(output);
    expect(raw['version'], 2);
    expect(raw['selected'], 'telemetry');
    for (final entry in objects.entries) {
      final item = raw['data']['telemetry'][entry.key] as Map;
      expect(item['id'], int.parse(entry.key));
      for (final field in entry.value.entries) {
        expect(
          item[field.key],
          field.value,
          reason: '${entry.key} / ${field.key}',
        );
      }
    }
    final roundTrip = importRmuiJson(output);
    expect(roundTrip.warnings, isEmpty);
    expect(exportToRmuiJson(roundTrip.document), output);
  });

  test('空 v2 建立默认画面，非法根或画面结构给出格式错误', () {
    expect(_v2({}).document.frames.single.groups.single.name, 'Default');
    for (final text in [
      'null',
      '[]',
      '{"version":2}',
      '{"version":2,"data":{"a":[]}}',
    ]) {
      expect(() => importRmuiJson(text), throwsFormatException);
    }
  });
}
