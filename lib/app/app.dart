import 'package:material_ui/material_ui.dart';

class DiyaApp extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'Diya',
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: Center(child: Text('Diya'))),
    );
  }
}
