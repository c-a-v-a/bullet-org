import 'package:bullet_org/controllers/entry_archive_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'day_selector_page.dart';

class MonthSelectorPage extends StatelessWidget {
  const MonthSelectorPage({
    super.key,
    required this.year,
    required this.controller
  });

  final String year;
  final EntryArchiveController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Select Month ($year)'),),
      body: ListenableBuilder(
        listenable: controller, 
        builder: (context, _) {
          final months = controller.monthsForYear(year);

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: months.length,
            itemBuilder: (context, index) {
              final month = months[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: const Icon(Icons.calendar_month),
                  title: Text(
                    month,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => DaySelectorPage(
                          year: year,
                          month: month,
                          controller: controller
                        ),
                      )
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