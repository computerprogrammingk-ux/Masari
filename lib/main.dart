import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/masari_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://sahxyjfvsrayxdtryppi.supabase.co',
    publishableKey: 'sb_publishable_db1DRA2GTz27arvXC9P2Mg_tNBZUh6Y',
  );

  runApp(const MasariApp());
}
