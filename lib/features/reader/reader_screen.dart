import 'package:flutter/material.dart';
import '../../app/theme.dart';
import '../../main.dart';
import '../../models/story.dart';

class ReaderScreen extends StatelessWidget {
  const ReaderScreen({super.key, required this.story});
  final Story story;

  @override
  Widget build(BuildContext context) {
    final lang = AppSettings.instance.lang;
    return Scaffold(
      appBar: AppBar(title: Text(story.title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(26, 8, 26, 60),
        children: [
          for (final p in story.paragraphs)
            Padding(
              padding: const EdgeInsets.only(bottom: 22),
              child: Text(
                p,
                textAlign: lang == 'ar' ? TextAlign.right : TextAlign.left,
                style: TextStyle(
                  color: Palette.textSecondary,
                  fontSize: 17,
                  height: lang == 'ar' ? 1.9 : 1.75,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
