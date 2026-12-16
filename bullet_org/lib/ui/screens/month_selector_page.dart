import 'package:bullet_org/stores/entry_archive_store.dart';
import 'package:material_ui/material_ui.dart';
import 'day_selector_page.dart';

class MonthSelectorPage extends StatelessWidget {
  const MonthSelectorPage({
    super.key,
    required this.year,
    required this.store,
  });

  final String year;
  final EntryArchiveStore store;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Select Month ($year)')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final months = store.monthsForYear(year);

          if (months.isEmpty) {
            return Center(child: Text('No months found for $year.'));
          }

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
                          store: store,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}