library;

import 'package:drift/native.dart';
import 'package:myhealthcare/data/db/app_database.dart';

AppDatabase newTestDatabase() => AppDatabase(NativeDatabase.memory());
