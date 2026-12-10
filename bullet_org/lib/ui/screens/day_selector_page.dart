import 'package:bullet_org/controllers/entry_archive_controller.dart';
import 'package:bullet_org/models/day.dart';
import 'package:bullet_org/ui/screens/daily_entries_page.dart';
import 'package:material_ui/material_ui.dart';

class DaySelectorPage extends StatelessWidget {
  const DaySelectorPage({
    super.key,
    required this.year,
    required this.month,
    required this.controller
  });

  final String year;
  final String month;
  final EntryArchiveController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("$month $year")),
      body: ListenableBuilder(
        listenable: controller, 
        builder: (context, _) {
          final List<Day> days = controller.daysForMonth(year, month);

          if (days.isEmpty) {
            return Center(
              child: Text("No days found for $month $year"),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: days.length,
            itemBuilder: (context, index) {
              final day = days[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(day.label),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => DailyEntriesPage(
                          day: day,
                          controller: controller,
                          year: year,
                          month: month,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        }
      )
    );
  }
}