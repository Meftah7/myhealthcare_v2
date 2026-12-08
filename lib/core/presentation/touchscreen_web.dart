import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

bool get hasTouchscreen =>
    web.window.navigator.maxTouchPoints > 0 ||
    (web.window.has('ontouchstart') &&
        web.window.matchMedia('(any-pointer: coarse)').matches);
