import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_flavors_demo/app_flavor.dart';
import 'package:flutter_flavors_demo/MyApp.dart';
import 'package:flutter_flavors_demo/controllers/firebase_controller.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseController.instance.initialize();

  await FirebaseAppCheck.instance.activate(
    androidProvider: AndroidProvider.debug,
    appleProvider: AppleProvider.debug,
  );
  runApp(const MyApp(flavor: AppFlavor.admin));
}
