import 'package:bullet_org/controllers/entry_archive_controller.dart';
import 'package:bullet_org/ui/screens/month_selector_page.dart';
import 'package:material_ui/material_ui.dart';

class YearSelectorPage extends StatefulWidget {
  const YearSelectorPage({
    super.key,
    required this.controller
  });

  final EntryArchiveController controller;

  @override
  State<YearSelectorPage> createState() => _YearSelectorPageState();
}

class _YearSelectorPageState extends State<YearSelectorPage> {
  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Select Year')),
      body: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          if (widget.controller.isLoading && widget.controller.years.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (widget.controller.error != null && widget.controller.years.isEmpty) {
            return Center(child: Text(widget.controller.error!));
          }

          final years = widget.controller.years;

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: years.length,
            itemBuilder: (context, index) {
              final year = years[index];

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: const Icon(Icons.calendar_month),
                  title: Text(
                    year,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => MonthSelectorPage(year: year, controller: widget.controller),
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