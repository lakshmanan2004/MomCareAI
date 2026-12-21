import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/widgets/ios_cupertino_date_picker.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import '../home/widgets/mom_filter_dropdown.dart';
import 'doctor_questions_screen.dart';
import 'health_entry_screen.dart';
import 'health_records_screen.dart';
import 'health_tracking_store.dart';
import 'appointment_repository.dart';
import 'standalone_reminder_repository.dart';
import '../../authentication/auth_controller.dart';

String appointmentTypeLabel(AppointmentType type, bool isTamil) {
  return switch (type) {
    AppointmentType.regularCheckup =>
      isTamil ? 'வழக்கமான பரிசோதனை' : 'Regular Checkup',
    AppointmentType.ultrasoundScan =>
      isTamil ? 'அல்ட்ராசவுண்ட் / ஸ்கேன்' : 'Ultrasound / Scan',
    AppointmentType.bloodTest => isTamil ? 'ரத்த பரிசோதனை' : 'Blood Test',
    AppointmentType.specialistConsultation =>
      isTamil ? 'சிறப்பு மருத்துவர் ஆலோசனை' : 'Specialist Consultation',
    AppointmentType.other => isTamil ? 'மற்றவை' : 'Other',
  };
}

String appointmentStatusLabel(AppointmentStatus status, bool isTamil) {
  return switch (status) {
    AppointmentStatus.upcoming => isTamil ? 'வரவிருக்கும்' : 'Upcoming',
    AppointmentStatus.completed => isTamil ? 'நிறைவடைந்தது' : 'Completed',
    AppointmentStatus.cancelled =>
      isTamil ? 'ரத்து செய்யப்பட்டது' : 'Cancelled',
  };
}

bool _isPastUnresolvedAppointment(AppointmentItem item) {
  return item.status == AppointmentStatus.upcoming &&
      item.dateTime.isBefore(DateTime.now());
}

String appointmentDisplayStatusLabel(AppointmentItem item, bool isTamil) {
  if (_isPastUnresolvedAppointment(item)) {
    return isTamil ? 'கடந்தது' : 'Past';
  }
  return appointmentStatusLabel(item.status, isTamil);
}

String appointmentReminderLabel(
  AppointmentReminderOption option,
  bool isTamil,
) {
  return switch (option) {
    AppointmentReminderOption.none =>
      isTamil ? 'நினைவூட்டல் இல்லை' : 'No Reminder',
    AppointmentReminderOption.atTime =>
      isTamil ? 'நேரத்தில்' : 'At Appointment Time',
    AppointmentReminderOption.minutes15 =>
      isTamil ? '15 நிமிடங்களுக்கு முன்' : '15 Minutes Before',
    AppointmentReminderOption.minutes30 =>
      isTamil ? '30 நிமிடங்களுக்கு முன்' : '30 Minutes Before',
    AppointmentReminderOption.hour1 =>
      isTamil ? '1 மணி நேரத்திற்கு முன்' : '1 Hour Before',
    AppointmentReminderOption.day1 =>
      isTamil ? '1 நாளுக்கு முன்' : '1 Day Before',
  };
}

bool _isSameCalendarDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Appointments Dashboard with Today's, Upcoming, Past, and Cancelled sections,
/// plus List / Calendar view toggle and Book Appointment action.
class AppointmentsDashboardScreen extends StatefulWidget {
  const AppointmentsDashboardScreen({super.key});

  @override
  State<AppointmentsDashboardScreen> createState() =>
      _AppointmentsDashboardScreenState();
}

class _AppointmentsDashboardScreenState
    extends State<AppointmentsDashboardScreen> {
  final LocalHealthTrackingStore _store = LocalHealthTrackingStore.instance;
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (AuthController.instance.isAuthenticated) _reload();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      await AppointmentRepository.shared.refresh();
    } catch (_) {
      _failed = true;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool _calendarMode = false;
  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDate = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );

  void _openBookAppointment() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const BookEditAppointmentScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
          l10n.appointmentsTitle,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _openBookAppointment,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(l10n.bookAppointmentLabel),
              style: FilledButton.styleFrom(
                backgroundColor: palette.accentColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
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
              final now = DateTime.now();
              final todayStart = DateTime(now.year, now.month, now.day);
              if (_loading) {
                return const Center(child: CircularProgressIndicator());
              }
              if (_failed) {
                return Center(
                  child: TextButton(
                    onPressed: _reload,
                    child: Text(
                      l10n.isTamil
                          ? 'சந்திப்புகளைப் பெற முடியவில்லை. மீண்டும் முயலவும்.'
                          : 'Couldn’t load visits. Tap to retry.',
                    ),
                  ),
                );
              }
              final all = _store.appointments;

              final todayList =
                  all
                      .where(
                        (a) =>
                            a.status != AppointmentStatus.cancelled &&
                            _isSameCalendarDay(a.dateTime, now),
                      )
                      .toList()
                    ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

              final upcomingList =
                  all
                      .where(
                        (a) =>
                            a.status == AppointmentStatus.upcoming &&
                            a.dateTime.isAfter(
                              todayStart
                                  .add(const Duration(days: 1))
                                  .subtract(const Duration(milliseconds: 1)),
                            ),
                      )
                      .toList()
                    ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

              final pastList =
                  all
                      .where(
                        (a) =>
                            a.status != AppointmentStatus.cancelled &&
                            a.dateTime.isBefore(todayStart),
                      )
                      .toList()
                    ..sort((a, b) => b.dateTime.compareTo(a.dateTime));

              final cancelledList =
                  all
                      .where((a) => a.status == AppointmentStatus.cancelled)
                      .toList()
                    ..sort((a, b) => b.dateTime.compareTo(a.dateTime));

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.appointmentsTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _IosSlidingViewToggle(
                          palette: palette,
                          calendarMode: _calendarMode,
                          listLabel: l10n.listLabel,
                          calendarLabel: l10n.calendarLabel,
                          onChanged: (next) {
                            if (next != _calendarMode) {
                              setState(() => _calendarMode = next);
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 20,
                          padding: const EdgeInsets.all(14),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const DoctorQuestionsScreen(),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  color: palette.badgeFill,
                                ),
                                child: Icon(
                                  Icons.question_answer_outlined,
                                  color: palette.accentColor,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.doctorQuestionsTitle,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    Text(
                                      l10n.isTamil
                                          ? '${_store.pendingDoctorQuestionsCount} சந்தேகங்கள் · சந்திப்புக்குப் பின் பதிலைக் குறிக்கலாம்'
                                          : '${_store.pendingDoctorQuestionsCount} doubts to ask · Note answers after visit',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: palette.subtitleColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: palette.subtitleColor,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        if (_calendarMode) ...[
                          _AppointmentCalendarCard(
                            palette: palette,
                            focusedMonth: _focusedMonth,
                            selectedDate: _selectedDate,
                            appointments: all,
                            onMonthChanged: (nextMonth) {
                              setState(() {
                                _focusedMonth = nextMonth;
                              });
                            },
                            onDateSelected: (day) {
                              setState(() {
                                _selectedDate = day;
                              });
                            },
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Appointments on ${formatRecordDate(_selectedDate)}',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: palette.titleColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ..._buildSectionCards(
                            context: context,
                            palette: palette,
                            isTamil: l10n.isTamil,
                            items: all
                                .where(
                                  (a) => _isSameCalendarDay(
                                    a.dateTime,
                                    _selectedDate,
                                  ),
                                )
                                .toList(),
                            emptyText: 'No appointments on this date.',
                          ),
                        ] else if (all.isEmpty) ...[
                          MomGlassCard(
                            palette: palette,
                            borderRadius: 24,
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.calendar_month_outlined,
                                  size: 42,
                                  color: palette.accentColor,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  l10n.noAppointmentsYet,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: palette.titleColor,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Add a visit to see it here.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: palette.subtitleColor,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                FilledButton.icon(
                                  onPressed: _openBookAppointment,
                                  icon: const Icon(Icons.add_rounded),
                                  label: Text(l10n.bookAppointmentLabel),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: palette.accentColor,
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          _buildGroupHeader(
                            palette,
                            l10n.todaysAppointmentsLabel,
                          ),
                          ..._buildSectionCards(
                            context: context,
                            palette: palette,
                            isTamil: l10n.isTamil,
                            items: todayList,
                            emptyText: 'No appointments scheduled for today.',
                          ),
                          const SizedBox(height: 14),
                          _buildGroupHeader(
                            palette,
                            l10n.upcomingAppointmentsLabel,
                          ),
                          ..._buildSectionCards(
                            context: context,
                            palette: palette,
                            isTamil: l10n.isTamil,
                            items: upcomingList,
                            emptyText: 'No upcoming appointments.',
                          ),
                          const SizedBox(height: 14),
                          _buildGroupHeader(palette, 'Past Appointments'),
                          ..._buildSectionCards(
                            context: context,
                            palette: palette,
                            isTamil: l10n.isTamil,
                            items: pastList,
                            emptyText: 'No past appointments.',
                          ),
                          const SizedBox(height: 14),
                          _buildGroupHeader(palette, 'Cancelled Appointments'),
                          ..._buildSectionCards(
                            context: context,
                            palette: palette,
                            isTamil: l10n.isTamil,
                            items: cancelledList,
                            emptyText: 'No cancelled appointments.',
                          ),
                        ],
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

  Widget _buildGroupHeader(MomDashboardPalette palette, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: palette.titleColor,
        ),
      ),
    );
  }

  List<Widget> _buildSectionCards({
    required BuildContext context,
    required MomDashboardPalette palette,
    required bool isTamil,
    required List<AppointmentItem> items,
    required String emptyText,
  }) {
    if (items.isEmpty) {
      return [
        MomGlassCard(
          palette: palette,
          borderRadius: 18,
          padding: const EdgeInsets.all(16),
          child: Text(
            emptyText,
            style: TextStyle(fontSize: 13, color: palette.subtitleColor),
          ),
        ),
      ];
    }

    return items
        .map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: MomGlassCard(
              palette: palette,
              borderRadius: 20,
              padding: const EdgeInsets.all(16),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      AppointmentDetailsScreen(appointmentId: item.id),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(13),
                      color: palette.badgeFill,
                    ),
                    child: Icon(
                      Icons.medical_services_outlined,
                      color: palette.accentColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.doctorName,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.titleColor,
                                ),
                              ),
                            ),
                            Builder(
                              builder: (context) {
                                final isPast =
                                    _isPastUnresolvedAppointment(item);
                                final isCancelled =
                                    item.status == AppointmentStatus.cancelled;
                                final bgColor = isCancelled
                                    ? const Color(0xFFD9385A)
                                        .withValues(alpha: 0.14)
                                    : isPast
                                        ? palette.subtitleColor
                                            .withValues(alpha: 0.14)
                                        : palette.badgeFill;
                                final fgColor = isCancelled
                                    ? const Color(0xFFD9385A)
                                    : isPast
                                        ? palette.subtitleColor
                                        : palette.accentColor;
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: bgColor,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    appointmentDisplayStatusLabel(item, isTamil),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: fgColor,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.hospitalName,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: palette.subtitleColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${formatRecordDate(item.dateTime)} · ${formatEntryTime(item.dateTime)} · ${appointmentTypeLabel(item.type, isTamil)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.subtitleColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: palette.subtitleColor,
                  ),
                ],
              ),
            ),
          ),
        )
        .toList();
  }
}

class _AppointmentCalendarCard extends StatelessWidget {
  const _AppointmentCalendarCard({
    required this.palette,
    required this.focusedMonth,
    required this.selectedDate,
    required this.appointments,
    required this.onMonthChanged,
    required this.onDateSelected,
  });

  final MomDashboardPalette palette;
  final DateTime focusedMonth;
  final DateTime selectedDate;
  final List<AppointmentItem> appointments;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime> onDateSelected;

  @override
  Widget build(BuildContext context) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final firstOfMonth = DateTime(focusedMonth.year, focusedMonth.month, 1);
    final daysInMonth = DateTime(
      focusedMonth.year,
      focusedMonth.month + 1,
      0,
    ).day;
    final leadingBlanks = firstOfMonth.weekday % 7;

    return MomGlassCard(
      palette: palette,
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => onMonthChanged(
                  DateTime(focusedMonth.year, focusedMonth.month - 1),
                ),
                icon: Icon(
                  Icons.chevron_left_rounded,
                  color: palette.titleColor,
                ),
              ),
              Expanded(
                child: Text(
                  '${months[focusedMonth.month - 1]} ${focusedMonth.year}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.titleColor,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => onMonthChanged(
                  DateTime(focusedMonth.year, focusedMonth.month + 1),
                ),
                icon: Icon(
                  Icons.chevron_right_rounded,
                  color: palette.titleColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: const ['S', 'M', 'T', 'W', 'T', 'F', 'S']
                .map(
                  (d) => SizedBox(
                    width: 34,
                    child: Text(
                      d,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: leadingBlanks + daysInMonth,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
            ),
            itemBuilder: (context, index) {
              if (index < leadingBlanks) {
                return const SizedBox.shrink();
              }
              final dayNum = index - leadingBlanks + 1;
              final date = DateTime(
                focusedMonth.year,
                focusedMonth.month,
                dayNum,
              );
              final isSelected = _isSameCalendarDay(date, selectedDate);
              final hasAppointment = appointments.any(
                (a) =>
                    a.status != AppointmentStatus.cancelled &&
                    _isSameCalendarDay(a.dateTime, date),
              );

              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onDateSelected(date),
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? palette.accentColor
                        : (hasAppointment
                              ? palette.badgeFill
                              : Colors.transparent),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$dayNum',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: (isSelected || hasAppointment)
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isSelected ? Colors.white : palette.titleColor,
                        ),
                      ),
                      if (hasAppointment)
                        Container(
                          margin: const EdgeInsets.only(top: 2),
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isSelected
                                ? Colors.white
                                : palette.accentColor,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Form screen to book a new appointment or edit an existing one.
class BookEditAppointmentScreen extends StatefulWidget {
  const BookEditAppointmentScreen({super.key, this.existingAppointment});

  final AppointmentItem? existingAppointment;

  @override
  State<BookEditAppointmentScreen> createState() =>
      _BookEditAppointmentScreenState();
}

class _BookEditAppointmentScreenState extends State<BookEditAppointmentScreen> {
  final _formKey = GlobalKey<FormState>();
  final LocalHealthTrackingStore _store = LocalHealthTrackingStore.instance;

  late final TextEditingController _doctorController;
  late final TextEditingController _hospitalController;
  late final TextEditingController _specializationController;
  late final TextEditingController _locationController;
  late final TextEditingController _notesController;

  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  late AppointmentType _selectedType;
  late AppointmentReminderOption _selectedReminder;
  String? _dateError;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingAppointment;
    _doctorController = TextEditingController(text: existing?.doctorName ?? '');
    _hospitalController = TextEditingController(
      text: existing?.hospitalName ?? '',
    );
    _specializationController = TextEditingController(
      text: existing?.specialization ?? '',
    );
    _locationController = TextEditingController(text: existing?.location ?? '');
    _notesController = TextEditingController(text: existing?.notes ?? '');

    final base =
        existing?.dateTime ?? DateTime.now().add(const Duration(days: 1));
    _selectedDate = DateTime(base.year, base.month, base.day);
    _selectedTime = TimeOfDay.fromDateTime(base);
    _selectedType = existing?.type ?? AppointmentType.regularCheckup;
    _selectedReminder = existing?.reminder ?? _store.defaultAppointmentReminder;
  }

  @override
  void dispose() {
    _doctorController.dispose();
    _hospitalController.dispose();
    _specializationController.dispose();
    _locationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final isEditing = widget.existingAppointment != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final picked = await showIosCupertinoDatePicker(
      context: context,
      initialDate: _selectedDate,
      minimumDate: isEditing ? DateTime(now.year - 1) : todayStart,
      maximumDate: DateTime(now.year + 3),
      surfaceColor: palette.scaffoldBackground,
      accentColor: palette.accentColor,
      textSecondaryColor: palette.subtitleColor,
      borderColor: palette.trackColor,
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _dateError = null;
      });
    }
  }

  Future<void> _pickTime() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final picked = await showIosCupertinoTimePicker(
      context: context,
      initialTime: _selectedTime,
      surfaceColor: palette.scaffoldBackground,
      accentColor: palette.accentColor,
      textSecondaryColor: palette.subtitleColor,
      borderColor: palette.trackColor,
    );
    if (picked != null) {
      setState(() {
        _selectedTime = picked;
      });
    }
  }

  final _newId = 'appt_${DateTime.now().microsecondsSinceEpoch}';
  bool _saving = false;
  Future<void> _submit() async {
    if (_saving) return;
    final validForm = _formKey.currentState?.validate() ?? false;
    final todayStart = DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    );
    final isEditing = widget.existingAppointment != null;

    if (!isEditing && _selectedDate.isBefore(todayStart)) {
      setState(() {
        _dateError = 'Past dates cannot be selected for new appointments.';
      });
      return;
    }
    if (!validForm) return;

    final combinedDateTime = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );
    if (!isEditing && combinedDateTime.isBefore(DateTime.now())) {
      setState(() {
        _dateError = 'Please choose a future date and time for new appointments.';
      });
      return;
    }

    final item = AppointmentItem(
      id: widget.existingAppointment?.id ?? _newId,
      status: widget.existingAppointment?.status ?? AppointmentStatus.upcoming,
      doctorName: _doctorController.text.trim(),
      hospitalName: _hospitalController.text.trim(),
      specialization: _specializationController.text.trim(),
      dateTime: combinedDateTime,
      type: _selectedType,
      location: _locationController.text.trim(),
      notes: _notesController.text.trim(),
      reminder: _selectedReminder,
    );
    if (AuthController.instance.isAuthenticated) {
      setState(() => _saving = true);
      try {
        await AppointmentRepository.shared.save(item, create: !isEditing);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context).isTamil
                    ? 'சேமிக்க முடியவில்லை. மீண்டும் முயலவும்.'
                    : 'Couldn’t save this visit. Your details are still here. Please try again.',
              ),
            ),
          );
        }
        return;
      } finally {
        if (mounted) setState(() => _saving = false);
      }
      if (!mounted) return;
    } else if (isEditing) {
      _store.updateAppointment(item);
    } else {
      _store.addAppointment(item);
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isEditing ? 'Appointment updated.' : 'Appointment saved.',
        ),
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final l10n = AppLocalizations.of(context);
    final isEditing = widget.existingAppointment != null;

    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: palette.titleColor),
        title: Text(
          isEditing ? 'Edit Appointment' : l10n.bookAppointmentLabel,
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
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: MomGlassCard(
                  palette: palette,
                  borderRadius: 24,
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _doctorController,
                          decoration: InputDecoration(
                            labelText: "Doctor's Name *",
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? "Please enter the doctor's name."
                              : null,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _hospitalController,
                          decoration: InputDecoration(
                            labelText: 'Hospital / Clinic Name *',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Please enter the hospital or clinic name.'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _specializationController,
                          decoration: InputDecoration(
                            labelText: 'Specialization (Optional)',
                            hintText: 'e.g. OB-GYN',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: _pickDate,
                                child: InputDecorator(
                                  decoration: InputDecoration(
                                    labelText: 'Appointment Date *',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    suffixIcon: Icon(
                                      Icons.calendar_today_rounded,
                                      size: 16,
                                      color: palette.accentColor,
                                    ),
                                  ),
                                  child: Text(formatRecordDate(_selectedDate)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: _pickTime,
                                child: InputDecorator(
                                  decoration: InputDecoration(
                                    labelText: 'Appointment Time *',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    suffixIcon: Icon(
                                      Icons.access_time_rounded,
                                      size: 16,
                                      color: palette.accentColor,
                                    ),
                                  ),
                                  child: Text(_selectedTime.format(context)),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_dateError != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            _dateError!,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFFD9385A),
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        DropdownButtonFormField<AppointmentType>(
                          initialValue: _selectedType,
                          dropdownColor: palette.scaffoldBackground,
                          decoration: InputDecoration(
                            labelText: 'Appointment Type',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          items: AppointmentType.values
                              .map(
                                (t) => DropdownMenuItem(
                                  value: t,
                                  child: Text(
                                    appointmentTypeLabel(t, l10n.isTamil),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _selectedType = val);
                            }
                          },
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<AppointmentReminderOption>(
                          initialValue: _selectedReminder,
                          dropdownColor: palette.scaffoldBackground,
                          decoration: InputDecoration(
                            labelText: 'Remind me',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          items: AppointmentReminderOption.values
                              .map(
                                (r) => DropdownMenuItem(
                                  value: r,
                                  child: Text(
                                    appointmentReminderLabel(r, l10n.isTamil),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _selectedReminder = val);
                            }
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _locationController,
                          decoration: InputDecoration(
                            labelText: 'Location (Optional)',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _notesController,
                          maxLines: 2,
                          decoration: InputDecoration(
                            labelText: 'Notes (Optional)',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Manage reminder timing and notifications in your device settings.',
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.subtitleColor,
                          ),
                        ),
                        const SizedBox(height: 18),
                        FilledButton(
                          onPressed: _saving ? null : _submit,
                          style: FilledButton.styleFrom(
                            backgroundColor: palette.accentColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            isEditing
                                ? 'Update Appointment'
                                : 'Save Appointment',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Details screen for a single appointment with Edit, Reschedule, and Cancel
/// (with confirmation) actions.
class AppointmentDetailsScreen extends StatelessWidget {
  const AppointmentDetailsScreen({super.key, required this.appointmentId});

  final String appointmentId;

  Future<void> _reschedule(
    BuildContext context,
    AppointmentItem current,
  ) async {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final initialDate = current.dateTime.isBefore(todayStart)
        ? todayStart
        : current.dateTime;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final pickedDate = await showIosCupertinoDatePicker(
      context: context,
      initialDate: initialDate,
      minimumDate: todayStart,
      maximumDate: DateTime(now.year + 3),
      surfaceColor: palette.scaffoldBackground,
      accentColor: palette.accentColor,
      textSecondaryColor: palette.subtitleColor,
      borderColor: palette.trackColor,
    );
    if (pickedDate == null || !context.mounted) return;

    final pickedTime = await showIosCupertinoTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current.dateTime),
      surfaceColor: palette.scaffoldBackground,
      accentColor: palette.accentColor,
      textSecondaryColor: palette.subtitleColor,
      borderColor: palette.trackColor,
    );
    if (pickedTime == null || !context.mounted) return;

    final newDateTime = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );
    if (newDateTime.isBefore(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please choose a future date and time to reschedule.'),
        ),
      );
      return;
    }
    if (AuthController.instance.isAuthenticated) {
      await _saveChange(
        context,
        current.copyWith(
          dateTime: newDateTime,
          status: AppointmentStatus.upcoming,
        ),
      );
      return;
    }
    LocalHealthTrackingStore.instance.rescheduleAppointment(
      current.id,
      newDateTime,
    );
  }

  Future<void> _saveChange(BuildContext context, AppointmentItem item) async {
    try {
      await AppointmentRepository.shared.save(item, create: false);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Couldn’t save the change. Please try again.'),
          ),
        );
      }
    }
  }

  Future<void> _confirmCancel(
    BuildContext context,
    MomDashboardPalette palette,
    AppointmentItem current,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          'Cancel Appointment?',
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Mark your appointment with ${current.doctorName} as cancelled?',
          style: TextStyle(color: palette.subtitleColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Confirm Cancel',
              style: TextStyle(
                color: Color(0xFFD9385A),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      if (AuthController.instance.isAuthenticated) {
        await _saveChange(
          context,
          current.copyWith(status: AppointmentStatus.cancelled),
        );
        return;
      }
      LocalHealthTrackingStore.instance.cancelAppointment(current.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final l10n = AppLocalizations.of(context);
    final store = LocalHealthTrackingStore.instance;

    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: palette.titleColor),
        title: Text(
          'Appointment Details',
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
              AppointmentItem? item;
              for (final a in store.appointments) {
                if (a.id == appointmentId) {
                  item = a;
                  break;
                }
              }
              if (item == null) {
                return Center(
                  child: Text(
                    'Appointment not found.',
                    style: TextStyle(color: palette.subtitleColor),
                  ),
                );
              }
              final current = item;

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
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                current.doctorName,
                                style: TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700,
                                  color: palette.titleColor,
                                ),
                              ),
                              if (current.specialization.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  current.specialization,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: palette.accentColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Text(
                                'Hospital / Clinic: ${current.hospitalName}',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: palette.titleColor,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Date & Time: ${formatRecordDate(current.dateTime)} · ${formatEntryTime(current.dateTime)}',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: palette.subtitleColor,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Type: ${appointmentTypeLabel(current.type, l10n.isTamil)}',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: palette.subtitleColor,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Status: ${appointmentDisplayStatusLabel(current, l10n.isTamil)}',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: current.status ==
                                          AppointmentStatus.cancelled
                                      ? const Color(0xFFD9385A)
                                      : _isPastUnresolvedAppointment(current)
                                          ? palette.subtitleColor
                                          : palette.accentColor,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Reminder: ${appointmentReminderLabel(current.reminder, l10n.isTamil)}',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: palette.subtitleColor,
                                ),
                              ),
                              if (current.location.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Location: ${current.location}',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: palette.subtitleColor,
                                  ),
                                ),
                              ],
                              if (current.notes.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  'Notes: ${current.notes}',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: palette.subtitleColor,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            if (_isPastUnresolvedAppointment(current))
                              FilledButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => BookEditAppointmentScreen(
                                      existingAppointment: current,
                                    ),
                                  ),
                                ),
                                icon: const Icon(Icons.edit_calendar_rounded),
                                label: Text(
                                  l10n.isTamil
                                      ? 'திருத்து / மாற்றியமை'
                                      : 'Edit / Reschedule',
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: palette.accentColor,
                                  foregroundColor: Colors.white,
                                ),
                              )
                            else ...[
                              FilledButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => BookEditAppointmentScreen(
                                      existingAppointment: current,
                                    ),
                                  ),
                                ),
                                icon: const Icon(Icons.edit_outlined),
                                label: const Text('Edit Appointment'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: palette.accentColor,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => _reschedule(context, current),
                                icon: const Icon(Icons.event_repeat_rounded),
                                label: const Text('Reschedule'),
                              ),
                            ],
                            if (AuthController.instance.isAuthenticated &&
                                current.status == AppointmentStatus.upcoming)
                              TextButton(
                                onPressed: () => _saveChange(
                                  context,
                                  current.copyWith(
                                    status: AppointmentStatus.completed,
                                  ),
                                ),
                                child: Text(
                                  l10n.isTamil ? 'முடிந்தது' : 'Mark complete',
                                ),
                              ),
                            if (AuthController.instance.isAuthenticated &&
                                (current.status != AppointmentStatus.upcoming ||
                                    _isPastUnresolvedAppointment(current)))
                              TextButton(
                                onPressed: () async {
                                  final ok = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: Text(
                                        l10n.isTamil
                                            ? 'சந்திப்பை நீக்கவா?'
                                            : 'Delete this appointment?',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, false),
                                          child: Text(
                                            l10n.isTamil ? 'வேண்டாம்' : 'Keep',
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, true),
                                          child: Text(
                                            l10n.isTamil ? 'நீக்கு' : 'Delete',
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (!context.mounted || ok != true) return;
                                  try {
                                    await AppointmentRepository.shared.delete(
                                      current.id,
                                    );
                                    if (context.mounted) Navigator.pop(context);
                                  } catch (_) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Couldn’t delete this appointment.',
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                },
                                child: Text(l10n.isTamil ? 'நீக்கு' : 'Delete'),
                              ),
                            if (current.status == AppointmentStatus.upcoming &&
                                !_isPastUnresolvedAppointment(current))
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _confirmCancel(context, palette, current),
                                icon: const Icon(
                                  Icons.cancel_outlined,
                                  color: Color(0xFFD9385A),
                                ),
                                label: const Text(
                                  'Cancel Appointment',
                                  style: TextStyle(color: Color(0xFFD9385A)),
                                ),
                              ),
                          ],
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

/// Upgraded Reminders section for the Mom Health Reminders tab.
/// Standalone Reminders screen opened directly when tapping a reminder notification.
class PersonalRemindersScreen extends StatelessWidget {
  const PersonalRemindersScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
          l10n.isTamil ? 'நினைவூட்டல்கள்' : 'Reminders',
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
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            child: RemindersSection(palette: palette, isDark: isDark),
          ),
        ),
      ),
    );
  }
}

class RemindersSection extends StatelessWidget {
  const RemindersSection({
    super.key,
    required this.palette,
    required this.isDark,
  });

  final MomDashboardPalette palette;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final store = LocalHealthTrackingStore.instance;

    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final upcoming =
            store.appointments
                .where(
                  (a) =>
                      a.reminderAt != null &&
                      !a.dateTime.isBefore(DateTime.now()),
                )
                .toList()
              ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MomGlassCard(
              palette: palette,
              borderRadius: 22,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.appointmentRemindersTitle,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AppointmentsDashboardScreen(),
                          ),
                        ),
                        icon: const Icon(
                          Icons.calendar_month_rounded,
                          size: 17,
                        ),
                        label: Text(l10n.appointmentsTitle),
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.accentColor,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Manage reminder timing and notifications in your device settings.',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.subtitleColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  MomFilterDropdown<AppointmentReminderOption>(
                    palette: palette,
                    label: 'Default Appointment Reminder',
                    value: store.defaultAppointmentReminder,
                    options: AppointmentReminderOption.values
                        .map(
                          (opt) => MomFilterOption(
                            value: opt,
                            label: appointmentReminderLabel(opt, l10n.isTamil),
                          ),
                        )
                        .toList(),
                    onChanged: (val) =>
                        store.setDefaultAppointmentReminder(val),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            StandaloneRemindersCard(palette: palette),
            const SizedBox(height: 14),
            Text(
              'Upcoming Reminders',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: palette.titleColor,
              ),
            ),
            const SizedBox(height: 8),
            if (upcoming.isEmpty)
              MomGlassCard(
                palette: palette,
                borderRadius: 20,
                padding: const EdgeInsets.all(20),
                child: Text(
                  'No upcoming appointment reminders yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: palette.subtitleColor,
                  ),
                ),
              )
            else
              ...upcoming.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: MomGlassCard(
                    palette: palette,
                    borderRadius: 18,
                    padding: const EdgeInsets.all(14),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            AppointmentDetailsScreen(appointmentId: item.id),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.notifications_none_rounded,
                          color: palette.accentColor,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${item.doctorName} · ${formatRecordDate(item.reminderAt!)}',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.titleColor,
                                ),
                              ),
                              Text(
                                '${formatEntryTime(item.reminderAt!)} · ${appointmentReminderLabel(item.reminder, l10n.isTamil)}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: palette.subtitleColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: palette.subtitleColor,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class StandaloneRemindersCard extends StatefulWidget {
  const StandaloneRemindersCard({super.key, required this.palette});
  final MomDashboardPalette palette;

  @override
  State<StandaloneRemindersCard> createState() =>
      _StandaloneRemindersCardState();
}

class _StandaloneRemindersCardState extends State<StandaloneRemindersCard> {
  final _repository = StandaloneReminderRepository();
  List<StandaloneReminder> _items = const [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (AuthController.instance.isAuthenticated) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final values = await _repository.fetch();
      if (mounted) setState(() => _items = values);
    } catch (_) {
      if (mounted) setState(() => _error = 'Unable to load reminders.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<(String, String, DateTime)?> _showReminderDialog({
    required String dialogTitle,
    String initialTitle = '',
    String initialNote = '',
    DateTime? initialRemindAt,
  }) async {
    final titleCtrl = TextEditingController(text: initialTitle);
    final noteCtrl = TextEditingController(text: initialNote);
    final now = DateTime.now();
    final minAllowed = initialRemindAt != null && initialRemindAt.isBefore(now)
        ? initialRemindAt
        : now;
    DateTime selectedAt =
        initialRemindAt ?? now.add(const Duration(minutes: 1));
    String? titleError;
    String? timeError;
    const quickTitles = [
      'Iron tablet',
      'Folic acid',
      'Calcium',
      'Drink water',
    ];

    return showDialog<(String, String, DateTime)?>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final palette = widget.palette;
          return AlertDialog(
            backgroundColor: palette.scaffoldBackground,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: Text(
              dialogTitle,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: palette.titleColor,
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (initialTitle.isEmpty) ...[
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: quickTitles
                          .map(
                            (preset) => ActionChip(
                              label: Text(
                                preset,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: palette.titleColor,
                                ),
                              ),
                              backgroundColor: palette.badgeFill,
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              onPressed: () => setDialogState(() {
                                titleCtrl.text = preset;
                                titleError = null;
                              }),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: titleCtrl,
                    onChanged: (_) {
                      if (titleError != null) {
                        setDialogState(() => titleError = null);
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'Title',
                      errorText: titleError,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Note (optional)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: Theme.of(ctx).brightness == Brightness.dark
                          ? Colors.white.withValues(alpha: 0.06)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: palette.accentColor.withValues(alpha: 0.18),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: IosInlineDateTimePicker(
                      scheduledAt: selectedAt,
                      minimumDate: minAllowed,
                      maximumDate: now.add(const Duration(days: 365 * 2)),
                      height: 150,
                      onChanged: (dt) => setDialogState(() {
                        selectedAt = dt;
                        timeError = null;
                      }),
                    ),
                  ),
                  if (timeError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      timeError!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFD9385A),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  final t = titleCtrl.text.trim();
                  if (t.isEmpty) {
                    setDialogState(() => titleError = 'Enter a reminder title');
                    return;
                  }
                  if (initialRemindAt == null &&
                      !selectedAt.isAfter(DateTime.now())) {
                    setDialogState(
                      () => timeError = 'Please choose a future date and time',
                    );
                    return;
                  }
                  Navigator.pop(ctx, (t, noteCtrl.text.trim(), selectedAt));
                },
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accentColor,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _create() async {
    final result = await _showReminderDialog(dialogTitle: 'New reminder');
    if (result == null || !mounted) return;
    try {
      final saved = await _repository.create(
        StandaloneReminder(
          id: 'rem_${DateTime.now().microsecondsSinceEpoch}',
          title: result.$1,
          note: result.$2,
          remindAt: result.$3,
          completed: false,
        ),
      );
      if (mounted) setState(() => _items = [..._items, saved]);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to save reminder. Try again.');
      }
    }
  }

  Future<void> _toggle(StandaloneReminder item) async {
    try {
      final updated = await _repository.update(
        item.copyWith(completed: !item.completed),
      );
      if (mounted) {
        setState(
          () => _items = _items
              .map((e) => e.id == updated.id ? updated : e)
              .toList(),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to update reminder. Try again.');
      }
    }
  }

  Future<void> _edit(StandaloneReminder item) async {
    final result = await _showReminderDialog(
      dialogTitle: 'Edit reminder',
      initialTitle: item.title,
      initialNote: item.note,
      initialRemindAt: item.remindAt,
    );
    if (result == null || !mounted) return;
    try {
      final updated = await _repository.update(
        item.copyWith(
          title: result.$1,
          note: result.$2,
          remindAt: result.$3,
        ),
      );
      if (mounted) {
        setState(
          () => _items = _items
              .map((e) => e.id == updated.id ? updated : e)
              .toList(),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to update reminder. Try again.');
      }
    }
  }

  Future<void> _remove(StandaloneReminder item) async {
    try {
      await _repository.delete(item.id);
      if (mounted) {
        setState(() => _items = _items.where((e) => e.id != item.id).toList());
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to delete reminder. Try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!AuthController.instance.isAuthenticated) {
      return const SizedBox.shrink();
    }
    return MomGlassCard(
      palette: widget.palette,
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Personal reminders',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: widget.palette.titleColor,
                  ),
                ),
              ),
              IconButton(
                onPressed: _create,
                icon: Icon(Icons.add_alert, color: widget.palette.accentColor),
                tooltip: 'Add reminder',
              ),
            ],
          ),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    _error!,
                    style: TextStyle(color: widget.palette.subtitleColor),
                  ),
                ),
                TextButton(onPressed: _load, child: const Text('Retry')),
              ],
            ),
          if (!_loading && _error == null && _items.isEmpty)
            Text(
              'No personal reminders yet.',
              style: TextStyle(color: widget.palette.subtitleColor),
            ),
          for (final item in _items)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: IconButton(
                onPressed: () => _toggle(item),
                icon: Icon(
                  item.completed
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                ),
              ),
              title: Text(
                item.title,
                style: TextStyle(
                  decoration: item.completed
                      ? TextDecoration.lineThrough
                      : null,
                ),
              ),
              subtitle: Text(
                () {
                  final base =
                      '${MaterialLocalizations.of(context).formatMediumDate(item.remindAt)} · ${TimeOfDay.fromDateTime(item.remindAt).format(context)}';
                  if (!item.completed && item.remindAt.isBefore(DateTime.now())) {
                    return '$base · Overdue';
                  }
                  return base;
                }(),
                style: (!item.completed && item.remindAt.isBefore(DateTime.now()))
                    ? const TextStyle(color: Color(0xFFD9385A))
                    : null,
              ),
              trailing: Wrap(
                children: [
                  IconButton(
                    onPressed: () => _edit(item),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    onPressed: () => _remove(item),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// iOS-style draggable sliding segmented control for switching between
/// List and Calendar views.
class _IosSlidingViewToggle extends StatefulWidget {
  const _IosSlidingViewToggle({
    required this.palette,
    required this.calendarMode,
    required this.listLabel,
    required this.calendarLabel,
    required this.onChanged,
  });

  final MomDashboardPalette palette;
  final bool calendarMode;
  final String listLabel;
  final String calendarLabel;
  final ValueChanged<bool> onChanged;

  @override
  State<_IosSlidingViewToggle> createState() => _IosSlidingViewToggleState();
}

class _IosSlidingViewToggleState extends State<_IosSlidingViewToggle> {
  double? _dragFraction; // 0.0 = List, 1.0 = Calendar

  double get _activeFraction => _dragFraction ?? (widget.calendarMode ? 1.0 : 0.0);

  void _updateFromLocalDx(double dx, double trackWidth) {
    final usable = (trackWidth - 8).clamp(1.0, double.infinity);
    final half = usable / 2;
    final fraction = ((dx - 4 - half / 2) / half).clamp(0.0, 1.0);
    setState(() => _dragFraction = fraction);
  }

  void _finishDrag(double velocity) {
    final current = _activeFraction;
    bool next;
    if (velocity.abs() > 260) {
      next = velocity > 0;
    } else {
      next = current >= 0.5;
    }
    setState(() => _dragFraction = null);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = widget.palette;
    final isDragging = _dragFraction != null;
    final alignX = (_activeFraction * 2.0) - 1.0; // -1.0..1.0

    final trackColor =
        palette.accentColor.withValues(alpha: isDark ? 0.16 : 0.10);
    final thumbColor = isDark
        ? palette.accentColor.withValues(alpha: 0.30)
        : Colors.white;

    return LayoutBuilder(
      builder: (context, constraints) {
        final trackWidth = constraints.maxWidth;
        return Semantics(
          label: '${widget.listLabel} / ${widget.calendarLabel}',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (d) =>
                _updateFromLocalDx(d.localPosition.dx, trackWidth),
            onHorizontalDragUpdate: (d) =>
                _updateFromLocalDx(d.localPosition.dx, trackWidth),
            onHorizontalDragEnd: (d) =>
                _finishDrag(d.velocity.pixelsPerSecond.dx),
            onHorizontalDragCancel: () =>
                setState(() => _dragFraction = null),
            child: Container(
              height: 44,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: trackColor,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: palette.accentColor
                      .withValues(alpha: isDark ? 0.24 : 0.14),
                ),
              ),
              child: Stack(
                children: [
                  AnimatedAlign(
                    alignment: Alignment(alignX, 0),
                    duration: isDragging
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: FractionallySizedBox(
                      widthFactor: 0.5,
                      heightFactor: 1.0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: thumbColor,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: [
                            BoxShadow(
                              color: palette.accentColor
                                  .withValues(alpha: isDark ? 0.25 : 0.16),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _ToggleSegmentLabel(
                          icon: Icons.list_rounded,
                          label: widget.listLabel,
                          selected: _activeFraction < 0.5,
                          palette: palette,
                          onTap: () => widget.onChanged(false),
                        ),
                      ),
                      Expanded(
                        child: _ToggleSegmentLabel(
                          icon: Icons.calendar_month_rounded,
                          label: widget.calendarLabel,
                          selected: _activeFraction >= 0.5,
                          palette: palette,
                          onTap: () => widget.onChanged(true),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ToggleSegmentLabel extends StatelessWidget {
  const _ToggleSegmentLabel({
    required this.icon,
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final MomDashboardPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? palette.accentColor : palette.subtitleColor;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
