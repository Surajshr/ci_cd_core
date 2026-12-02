import 'package:mobile_deploy/src/generators/template_engine/template_engine.dart';
import 'package:test/test.dart';

void main() {
  const engine = TemplateEngine();

  test('replaces placeholders', () {
    final rendered = engine.render(
      'Hello {{name}} from {{platform}}',
      {'name': 'foodapp', 'platform': 'flutter'},
    );
    expect(rendered, 'Hello foodapp from flutter');
  });

  test('unknown keys become empty', () {
    expect(engine.render('X={{missing}}.', const {}), 'X=.');
  });

  test('extracts placeholders', () {
    expect(
      engine.placeholders('{{a}} and {{b}} and {{a}}'),
      {'a', 'b'},
    );
  });
}
