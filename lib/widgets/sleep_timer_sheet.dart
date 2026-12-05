import 'package:flutter/material.dart';

import '../app_state.dart';
import '../utils.dart';

void showSleepTimerSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => ListenableBuilder(
      listenable: sleepTimer,
      builder: (_, __) {
        final tt = Theme.of(sheetContext).textTheme;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Sleep timer',
                    style: tt.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              if (sleepTimer.active)
                ListTile(
                  leading: const Icon(Icons.timer_rounded),
                  title: Text(
                    sleepTimer.isEndOfSong
                        ? 'Stops after this song'
                        : 'Stops in ${fmt(sleepTimer.remaining)}',
                  ),
                  trailing: TextButton(
                    onPressed: sleepTimer.cancel,
                    child: const Text('Turn off'),
                  ),
                ),
              for (final m in const [15, 30, 45, 60])
                ListTile(
                  leading: const Icon(Icons.bedtime_outlined),
                  title: Text(m == 60 ? '1 hour' : '$m minutes'),
                  onTap: () {
                    sleepTimer.startAfter(Duration(minutes: m));
                    Navigator.pop(sheetContext);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.music_note_rounded),
                title: const Text('End of this song'),
                onTap: () {
                  sleepTimer.startEndOfSong();
                  Navigator.pop(sheetContext);
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    ),
  );
}