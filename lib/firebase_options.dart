import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCgST0GcQxxzGem4wQUNsLoIOSiAT3t8K4',
    appId: '1:284943566871:android:d3ff1664b37659a2da7452',
    messagingSenderId: '284943566871',
    projectId: 'quickz-c9c7d',
    authDomain: 'quickz-c9c7d.firebaseapp.com',
    storageBucket: 'quickz-c9c7d.appspot.com',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCgST0GcQxxzGem4wQUNsLoIOSiAT3t8K4',
    appId: '1:284943566871:android:d3ff1664b37659a2da7452',
    messagingSenderId: '284943566871',
    projectId: 'quickz-c9c7d',
    storageBucket: 'quickz-c9c7d.appspot.com',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyCgST0GcQxxzGem4wQUNsLoIOSiAT3t8K4',
    appId: '1:284943566871:android:d3ff1664b37659a2da7452',
    messagingSenderId: '284943566871',
    projectId: 'quickz-c9c7d',
    storageBucket: 'quickz-c9c7d.appspot.com',
    iosBundleId: 'com.example.flipquiz',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyCgST0GcQxxzGem4wQUNsLoIOSiAT3t8K4',
    appId: '1:284943566871:android:d3ff1664b37659a2da7452',
    messagingSenderId: '284943566871',
    projectId: 'quickz-c9c7d',
    storageBucket: 'quickz-c9c7d.appspot.com',
    iosBundleId: 'com.example.flipquiz',
  );
}