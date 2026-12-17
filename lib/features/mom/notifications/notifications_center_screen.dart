import '../../authentication/auth_controller.dart';
import 'family_activity_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import 'notifications_store.dart';

String notificationCategoryLabel(AppNotificationCategory cat, bool isTamil) {
  return switch (cat) {
    AppNotificationCategory.all => isTamil ? 'அனைத்தும்' : 'All',
    AppNotificationCategory.appointments =>
      isTamil ? 'சந்திப்புகள்' : 'Appointments',
    AppNotificationCategory.pregnancyUpdates =>
      isTamil ? 'கர்ப்பகால புதுப்பிப்புகள்' : 'Pregnancy Updates',
    AppNotificationCategory.babyDevelopment =>
      isTamil ? 'குழந்தை வளர்ச்சி' : 'Baby Development',
    AppNotificationCategory.health => isTamil ? 'ஆரோக்கியம்' : 'Health',
    AppNotificationCategory.family => isTamil ? 'குடும்பம்' : 'Family',
  };
}

/// Dedicated Notifications Center with category filters, read/unread actions,
/// Mark All as Read, Delete, Clear All with confirmation, and Settings link.
class NotificationsCenterScreen extends StatefulWidget {
  const NotificationsCenterScreen({super.key});

  @override
  State<NotificationsCenterScreen> createState() =>
      _NotificationsCenterScreenState();
}

class _NotificationsCenterScreenState extends State<NotificationsCenterScreen> {
  final LocalNotificationsStore _store = LocalNotificationsStore.instance;
  AppNotificationCategory _selectedCategory = AppNotificationCategory.all;

  Future<void> _confirmClearAll(MomDashboardPalette palette) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          'Clear All Notifications?',
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Remove all notifications from this session preview?',
          style: TextStyle(color: palette.subtitleColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Clear All',
              style: TextStyle(
                color: Color(0xFFD9385A),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      _store.clearAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (AuthController.instance.isAuthenticated) {
      return const FamilyActivityScreen(page: ActivityPage.inbox);
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: palette.titleColor),
        title: Text(
          l10n.notificationsCenterTitle,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Notification Settings',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const NotificationSettingsScreen(),
              ),
            ),
            icon: Icon(Icons.tune_rounded, color: palette.titleColor),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: palette.backgroundGradient,
          ),
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _store,
            builder: (context, _) {
              final all = _store.items;
              final filtered = _selectedCategory == AppNotificationCategory.all
                  ? all
                  : all
                      .where((e) => e.category == _selectedCategory)
                      .toList();
              final unreadCount = _store.unreadCount;

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Text(
                                    l10n.notificationsCenterTitle,
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w700,
                                      color: palette.titleColor,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.badgeFill,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '$unreadCount ${l10n.unreadSuffix}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: palette.accentColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed:
                                  unreadCount == 0 ? null : _store.markAllAsRead,
                              icon: const Icon(Icons.done_all_rounded, size: 16),
                              label: Text(l10n.markAllReadLabel),
                            ),
                            OutlinedButton.icon(
                              onPressed: all.isEmpty
                                  ? null
                                  : () => _confirmClearAll(palette),
                              icon: const Icon(
                                Icons.delete_sweep_outlined,
                                size: 16,
                              ),
                              label: Text(l10n.clearAllLabel),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Category filter chips
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: AppNotificationCategory.values.map((cat) {
                              final selected = _selectedCategory == cat;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(
                                    notificationCategoryLabel(
                                      cat,
                                      l10n.isTamil,
                                    ),
                                  ),
                                  selected: selected,
                                  onSelected: (_) {
                                    setState(() {
                                      _selectedCategory = cat;
                                    });
                                  },
                                  selectedColor: palette.accentColor
                                      .withValues(alpha: 0.18),
                                  labelStyle: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: selected
                                        ? palette.accentColor
                                        : palette.titleColor,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Mock notification examples for UI preview — no push notifications are scheduled or sent.',
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.subtitleColor,
                          ),
                        ),
                        const SizedBox(height: 14),

                        if (filtered.isEmpty)
                          MomGlassCard(
                            palette: palette,
                            borderRadius: 22,
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.notifications_off_outlined,
                                  size: 38,
                                  color: palette.accentColor,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  l10n.noNotificationsYet,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: palette.titleColor,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          ...filtered.map(
                            (item) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: MomGlassCard(
                                palette: palette,
                                borderRadius: 20,
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        if (!item.isRead)
                                          Container(
                                            width: 8,
                                            height: 8,
                                            margin:
                                                const EdgeInsets.only(right: 8),
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: palette.accentColor,
                                            ),
                                          ),
                                        Expanded(
                                          child: Text(
                                            item.title,
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: item.isRead
                                                  ? FontWeight.w600
                                                  : FontWeight.w700,
                                              color: palette.titleColor,
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: palette.badgeFill,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            notificationCategoryLabel(
                                              item.category,
                                              l10n.isTamil,
                                            ),
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: palette.accentColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      item.description,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: palette.subtitleColor,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Text(
                                          item.timeLabel,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: palette.subtitleColor,
                                          ),
                                        ),
                                        const Spacer(),
                                        TextButton(
                                          onPressed: () {
                                            if (item.isRead) {
                                              _store.markAsUnread(item.id);
                                            } else {
                                              _store.markAsRead(item.id);
                                            }
                                          },
                                          child: Text(
                                            item.isRead
                                                ? 'Mark as Unread'
                                                : 'Mark as Read',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: palette.accentColor,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          onPressed: () =>
                                              _store.deleteNotification(
                                            item.id,
                                          ),
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: Color(0xFFD9385A),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Local UI notification category preferences screen.
class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    if (AuthController.instance.isAuthenticated) {
      return const FamilyActivityScreen(page: ActivityPage.settings);
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final store = LocalNotificationsStore.instance;

    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: palette.titleColor),
        title: Text(
          AppLocalizations.of(context).notificationSettingsTitle,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
        ),
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: palette.backgroundGradient,
          ),
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: store,
            builder: (context, _) {
              final prefs = store.preferences;
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 580),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 24,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Material(
                            type: MaterialType.transparency,
                            child: Column(
                            children: [
                              SwitchListTile.adaptive(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Appointment Updates'),
                                value: prefs.appointmentUpdates,
                                activeTrackColor: palette.accentColor,
                                onChanged: (v) => store.updatePreferences(
                                  prefs.copyWith(appointmentUpdates: v),
                                ),
                              ),
                              SwitchListTile.adaptive(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Pregnancy Updates'),
                                value: prefs.pregnancyUpdates,
                                activeTrackColor: palette.accentColor,
                                onChanged: (v) => store.updatePreferences(
                                  prefs.copyWith(pregnancyUpdates: v),
                                ),
                              ),
                              SwitchListTile.adaptive(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Baby Development Updates'),
                                value: prefs.babyDevelopmentUpdates,
                                activeTrackColor: palette.accentColor,
                                onChanged: (v) => store.updatePreferences(
                                  prefs.copyWith(babyDevelopmentUpdates: v),
                                ),
                              ),
                              SwitchListTile.adaptive(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Health Reminders'),
                                value: prefs.healthReminders,
                                activeTrackColor: palette.accentColor,
                                onChanged: (v) => store.updatePreferences(
                                  prefs.copyWith(healthReminders: v),
                                ),
                              ),
                              SwitchListTile.adaptive(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Family Activity Updates'),
                                value: prefs.familyActivityUpdates,
                                activeTrackColor: palette.accentColor,
                                onChanged: (v) => store.updatePreferences(
                                  prefs.copyWith(familyActivityUpdates: v),
                                ),
                              ),
                            ],
                          ),
                        ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Local UI preferences only — no actual notifications are scheduled or delivered.',
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.subtitleColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
