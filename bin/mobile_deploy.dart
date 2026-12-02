import 'dart:io';

import 'package:mobile_deploy/mobile_deploy.dart';

Future<void> main(List<String> arguments) async {
  final code = await runMobileDeploy(arguments);
  exit(code);
}
