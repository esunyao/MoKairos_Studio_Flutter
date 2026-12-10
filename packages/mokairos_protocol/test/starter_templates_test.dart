import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:test/test.dart';

void main() {
  const expectedKeys = {
    StarterTemplateId.blank: <String>{},
    StarterTemplateId.batteryGauge: {'battery.percent'},
    StarterTemplateId.attitudeDisplay: {'attitude.roll', 'attitude.pitch'},
    StarterTemplateId.linkStatus: {'link.status', 'link.latency'},
  };
  test('目录完整、模板标识唯一', () {
    expect(
      starterTemplates.map((t) => t.id),
      unorderedEquals(expectedKeys.keys),
    );
  });
  for (final template in starterTemplates) {
    test('${template.name} 保持独立标识和通用遥测绑定，预检通过', () {
      final doc = createDocumentFromTemplate(template.id, projectName: '实验面板');
      final another = createDocumentFromTemplate(template.id);
      expect(doc.projectId, isNot(another.projectId));
      expect(doc.activeFrameId, doc.frames.single.id);
      expect(doc.name, '实验面板');
      final frame = doc.frames.single;
      expect(frame.groups, hasLength(1));
      expect(
        frame.graphics.every((g) => g.groupId == frame.groups.single.id),
        isTrue,
      );
      expect(
        frame.graphics.map((g) => g.varKey).whereType<String>().toSet(),
        expectedKeys[template.id],
      );
      expect(preflightDocument(doc).errorCount, 0);
      expect(MkuiDocument.fromJson(doc.toJson()), doc);
    });
  }
}
