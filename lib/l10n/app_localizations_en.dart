// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get profile => 'Profile';

  @override
  String get signOut => 'Sign out';

  @override
  String get signOutConfirmTitle => 'Sign out?';

  @override
  String get signOutConfirmBody =>
      'You will need to sign in again to continue.';

  @override
  String get account => 'Account';

  @override
  String get roleStaff => 'Medical staff';

  @override
  String get rolePatient => 'Patient';

  @override
  String get rolePatientMale => 'Patient';

  @override
  String get rolePatientFemale => 'Patient';

  @override
  String get roleAdmin => 'Administrator';

  @override
  String get specialty => 'Specialty';

  @override
  String get jobTitle => 'Job title';

  @override
  String get licenseNo => 'License no.';

  @override
  String get department => 'Department';

  @override
  String get memberSince => 'Member since';

  @override
  String get managedByAdmin =>
      'These details are managed by your administrator.';

  @override
  String get none => '—';

  @override
  String get preferences => 'Preferences';

  @override
  String get theme => 'Theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'System default';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageArabic => 'العربية';

  @override
  String get translationNote =>
      'Full UI translation is in progress — for now the profile screen supports English and Arabic.';

  @override
  String get signInTitle => 'Sign in';

  @override
  String get signInSubtitle =>
      'Your records, appointments and care team — in one calm place.';

  @override
  String get sessionEndedNotice =>
      'Your session ended after 24 minutes of inactivity. Please sign in again.';

  @override
  String get email => 'Email';

  @override
  String get emailOrNationalIdHelper =>
      'You can also sign in with your national ID';

  @override
  String get emailOrNationalIdRequired => 'Enter your email or national ID';

  @override
  String get password => 'Password';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get startupFailedTitle => 'Couldn\'t load your data';

  @override
  String get startupFailedSubtitle =>
      'Something stopped the app from setting up its local database. Check your browser\'s storage settings (private browsing and some privacy extensions can block it), then try again.';

  @override
  String get technicalDetailsLabel => 'Technical details';

  @override
  String get uploadedByPatientTag => 'Uploaded by patient — not reviewed';

  @override
  String get uploadedByPatientNote =>
      'The patient uploaded this document. A clinician has not reviewed it, so it is not a clinic result.';

  @override
  String get refreshTooltip => 'Refresh';

  @override
  String get clearSearchTooltip => 'Clear search';

  @override
  String get closeTooltip => 'Close';

  @override
  String get restartConversationTooltip => 'Start a new conversation';

  @override
  String get passwordRequired => 'Enter your password';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get createPatientAccount => 'Create a patient account';

  @override
  String get demoAccounts => 'Demo accounts';

  @override
  String get demoQuickSignInHint => 'Tap an account to sign in instantly.';

  @override
  String get demoPatient => 'Patient';

  @override
  String get demoStaff => 'Staff';

  @override
  String get demoAdmin => 'Admin';

  @override
  String demoPasswordNote(String password) {
    return 'Password for all accounts: $password';
  }

  @override
  String get createAccount => 'Create account';

  @override
  String get editProfile => 'Edit profile';

  @override
  String get profilePhotoTitle => 'Profile photo';

  @override
  String get uploadPhotoAction => 'Upload photo';

  @override
  String get takePhotoAction => 'Take a photo';

  @override
  String get choosePhotoAction => 'Choose photo';

  @override
  String get removePhotoAction => 'Remove photo';

  @override
  String get photoUploadFailedError => 'Couldn\'t save that photo. Try again.';

  @override
  String get photoTooLargeError =>
      'That photo is too large. Choose a smaller one.';

  @override
  String get accountSection => 'Account';

  @override
  String get settingsSection => 'Settings';

  @override
  String get detailsSection => 'Details';

  @override
  String get medicalSectionOptional => 'Medical (optional)';

  @override
  String get fullName => 'Full name';

  @override
  String get validEmailRequired => 'Enter a valid email';

  @override
  String get passwordMinLength => 'At least 8 characters';

  @override
  String get phoneNumberRequired =>
      'Enter a phone number with at least 8 digits.';

  @override
  String get nationalIdRequired => 'Enter your National ID.';

  @override
  String get emailAlreadyRegistered =>
      'An account with this email already exists. Sign in instead.';

  @override
  String get nationalIdAlreadyRegistered =>
      'An account with this National ID already exists.';

  @override
  String get phoneOptional => 'Phone (optional)';

  @override
  String get dateOfBirth => 'Date of birth';

  @override
  String get gender => 'Gender';

  @override
  String get genderMale => 'Male';

  @override
  String get genderFemale => 'Female';

  @override
  String get nationalIdOptional => 'National ID (optional)';

  @override
  String get bloodType => 'Blood type';

  @override
  String get chronicConditions => 'Chronic conditions';

  @override
  String get commaSeparatedHelper => 'Comma-separated';

  @override
  String get allergies => 'Allergies';

  @override
  String get emergencyContact => 'Emergency contact';

  @override
  String get requiredField => 'Required';

  @override
  String get presenceOnDuty => 'On duty';

  @override
  String get presenceInConsultation => 'In consultation';

  @override
  String get presenceOnBreak => 'On break';

  @override
  String get presenceOffShift => 'Off shift';

  @override
  String get genderOther => 'Other';

  @override
  String get genderUndisclosed => 'Prefer not to say';

  @override
  String get appointmentStatusBooked => 'Booked';

  @override
  String get appointmentStatusConfirmed => 'Confirmed';

  @override
  String get appointmentStatusInProgress => 'In progress';

  @override
  String get appointmentStatusCompleted => 'Completed';

  @override
  String get appointmentStatusCancelled => 'Cancelled';

  @override
  String get appointmentStatusNoShow => 'No-show';

  @override
  String get walkInStatusWaiting => 'Waiting';

  @override
  String get walkInStatusCalled => 'Called';

  @override
  String get walkInStatusInProgress => 'In progress';

  @override
  String get walkInStatusDone => 'Done';

  @override
  String get walkInStatusCancelled => 'Cancelled';

  @override
  String get referralRequestStatusPending => 'Pending';

  @override
  String get referralRequestStatusActioned => 'Actioned in clinic';

  @override
  String get referralRequestStatusRejected => 'Rejected';

  @override
  String get riskBandLow => 'Low';

  @override
  String get riskBandMedium => 'Medium';

  @override
  String get riskBandHigh => 'High';

  @override
  String get recordTypeVisitNote => 'Visit note';

  @override
  String get recordTypeLabResult => 'Lab result';

  @override
  String get recordTypeImaging => 'Imaging';

  @override
  String get recordTypePrescription => 'Prescription';

  @override
  String get recordTypeVaccination => 'Vaccination';

  @override
  String get recordTypeDischarge => 'Discharge';

  @override
  String get recordTypeReferral => 'Referral';

  @override
  String get abnormalFlagNormal => 'Normal';

  @override
  String get abnormalFlagLow => 'Low';

  @override
  String get abnormalFlagHigh => 'High';

  @override
  String get abnormalFlagCritical => 'Critical';

  @override
  String get taskKindFollowUpDue => 'Follow-up due';

  @override
  String get taskKindUnreviewedAbnormalLab => 'Unreviewed abnormal lab';

  @override
  String get taskKindUnsignedNote => 'Unsigned note';

  @override
  String get taskKindMedicationReview => 'Medication review';

  @override
  String get taskKindReferralAction => 'Referral action';

  @override
  String get taskKindOther => 'Other';

  @override
  String get taskStatusOpen => 'Open';

  @override
  String get taskStatusInProgress => 'In progress';

  @override
  String get taskStatusDone => 'Done';

  @override
  String get taskStatusDismissed => 'Dismissed';

  @override
  String get riskFlagKindAbnormalVitals => 'Abnormal vitals';

  @override
  String get riskFlagKindAbnormalLab => 'Abnormal lab';

  @override
  String get riskFlagKindMedicationGap => 'Medication gap';

  @override
  String get riskFlagKindOverdueFollowUp => 'Overdue follow-up';

  @override
  String get riskFlagKindOther => 'Other';

  @override
  String get severityInfo => 'Info';

  @override
  String get severityWarning => 'Warning';

  @override
  String get severityUrgent => 'Urgent';

  @override
  String get flagSourceRule => 'Rule-based';

  @override
  String get flagSourceAi => 'AI';

  @override
  String get reminderKindStandard => 'Standard';

  @override
  String get reminderKindEscalated => 'Escalated';

  @override
  String get reminderKindConfirmRequest => 'Confirmation request';

  @override
  String get reminderChannelPush => 'Push';

  @override
  String get reminderChannelInApp => 'In-app';

  @override
  String get reminderChannelSms => 'SMS';

  @override
  String get reminderChannelEmail => 'Email';

  @override
  String get invoiceStatusPending => 'Pending';

  @override
  String get invoiceStatusPaid => 'Paid';

  @override
  String get invoiceStatusCancelled => 'Cancelled';

  @override
  String get invoiceStatusOverdue => 'Overdue';

  @override
  String get homeVisitStatusRequested => 'Requested';

  @override
  String get homeVisitStatusScheduled => 'Scheduled';

  @override
  String get homeVisitStatusCompleted => 'Completed';

  @override
  String get homeVisitStatusDeclined => 'Declined';

  @override
  String get homeVisitStatusCancelled => 'Cancelled';

  @override
  String get notificationCategoryAppointment => 'Appointment';

  @override
  String get notificationCategoryBilling => 'Billing';

  @override
  String get notificationCategoryLabResult => 'Lab result';

  @override
  String get notificationCategoryPrescription => 'Prescription';

  @override
  String get notificationCategoryMessage => 'Message';

  @override
  String get notificationCategorySystem => 'System';

  @override
  String get feedbackCategoryBug => 'Bug';

  @override
  String get feedbackCategoryFeatureRequest => 'Feature request';

  @override
  String get feedbackCategoryGeneralFeedback => 'General feedback';

  @override
  String get feedbackCategoryComplaint => 'Complaint';

  @override
  String get feedbackStatusOpen => 'Open';

  @override
  String get feedbackStatusResolved => 'Resolved';

  @override
  String get aiFeatureCareNavigator => 'Care Navigator';

  @override
  String get aiFeatureClinicalScribe => 'Clinical Scribe';

  @override
  String get aiFeaturePatientSummary => 'Patient Summary';

  @override
  String get nothingHere => 'Nothing here.';

  @override
  String get selectItemPlaceholder => 'Select an item to see its details.';

  @override
  String get confirm => 'Confirm';

  @override
  String get cancel => 'Cancel';

  @override
  String get tryAgain => 'Try again';

  @override
  String get riskBadgeLow => 'Low risk';

  @override
  String get riskBadgeMedium => 'Medium risk';

  @override
  String get riskBadgeHigh => 'High risk';

  @override
  String get severityChipInfo => 'Info';

  @override
  String get severityChipReview => 'Review';

  @override
  String get severityChipUrgent => 'Urgent';

  @override
  String get aiDisclaimer =>
      'Draft AI output — verify it before use. It is not medical advice and is never committed as clinical truth automatically.';

  @override
  String labReferenceSuffix(String reference) {
    return ', reference $reference';
  }

  @override
  String get notificationsTooltip => 'Notifications';

  @override
  String notificationsTooltipUnread(int count) {
    return 'Notifications ($count unread)';
  }

  @override
  String get greetingFallbackName => 'there';

  @override
  String get sectionYourHealth => 'Your health';

  @override
  String get sectionUpcomingAppointments => 'Upcoming appointments';

  @override
  String get sectionQuickActions => 'Quick actions';

  @override
  String get quickAppointmentTitle => 'Quick appointment';

  @override
  String get quickAppointmentSubtitle => 'Urgent or normal — get seen sooner';

  @override
  String get quickAppointmentSheetQuestion => 'How urgent is this visit?';

  @override
  String get urgencyUrgentTitle => 'Urgent';

  @override
  String get urgencyUrgentSubtitle =>
      'Auto-route me to the soonest available doctor';

  @override
  String get urgencyNormalTitle => 'Normal';

  @override
  String get urgencyNormalSubtitle =>
      'Choose a department, doctor and time myself';

  @override
  String get onSchedule => 'You\'re on the schedule';

  @override
  String get metricTicket => 'Ticket';

  @override
  String get metricMedicine => 'Medicine';

  @override
  String get metricLastVisit => 'Last visit';

  @override
  String allergiesInline(String list) {
    return 'Allergies: $list';
  }

  @override
  String get quickActionVitals => 'Vitals';

  @override
  String get quickActionMedications => 'Medications';

  @override
  String get quickActionAskDoctor => 'Ask your doctor';

  @override
  String get quickActionVisitedDoctors => 'Visited doctors';

  @override
  String get quickActionSickLeave => 'Sick leave';

  @override
  String get quickActionHomeCare => 'Home care';

  @override
  String get quickActionBilling => 'Billing';

  @override
  String get couldNotLoadAppointments => 'Could not load appointments.';

  @override
  String get noUpcomingAppointments => 'No upcoming appointments';

  @override
  String get tapToBookVisit => 'Tap to book a visit';

  @override
  String carouselPosition(int index, int count) {
    return '$index of $count';
  }

  @override
  String get previousAppointment => 'Previous appointment';

  @override
  String get nextAppointment => 'Next appointment';

  @override
  String get pauseAppointments => 'Pause appointment slideshow';

  @override
  String get resumeAppointments => 'Resume appointment slideshow';

  @override
  String get ticketOverline => 'TICKET';

  @override
  String roomNumber(String room) {
    return 'Room $room';
  }

  @override
  String bookedForName(String name) {
    return 'For $name';
  }

  @override
  String get appointmentsTitle => 'My appointments';

  @override
  String upcomingCount(int count) {
    return 'Upcoming ($count)';
  }

  @override
  String get nothingBookedNote =>
      'Nothing booked. Use Book now or Schedule above.';

  @override
  String historyCount(int count) {
    return 'History ($count)';
  }

  @override
  String get noPastVisitsNote => 'No past visits yet.';

  @override
  String get bookNowTitle => 'Book now';

  @override
  String get bookNowSubtitle => 'Soonest opening';

  @override
  String get scheduleTitle => 'Schedule';

  @override
  String get scheduleSubtitle => 'Pick a date';

  @override
  String ticketLabel(String tag) {
    return 'Ticket $tag';
  }

  @override
  String get reschedule => 'Reschedule';

  @override
  String get cancelAppointmentTitle => 'Cancel appointment?';

  @override
  String get cancelAppointmentMessage =>
      'This frees the slot for someone else.';

  @override
  String get cancelItLabel => 'Cancel it';

  @override
  String get clinicDaysHelp => 'Clinic days: Sunday–Thursday';

  @override
  String get clinicHoursHelp => 'Clinic hours: 08:00–20:00';

  @override
  String get pickTimeInRange => 'Pick a time between 08:00 and 20:00.';

  @override
  String get clinicHoursTitle => 'Clinic hours';

  @override
  String get clinicHoursSubtitle => 'Open days and hours';

  @override
  String get editScheduleAction => 'Edit schedule';

  @override
  String get scheduleEditorTitle => 'Weekly schedule';

  @override
  String get scheduleEditorSubtitle =>
      'Days and hours this doctor takes appointments.';

  @override
  String get worksThisDayLabel => 'Works this day';

  @override
  String get startTimeLabel => 'Start';

  @override
  String get endTimeLabel => 'End';

  @override
  String get slotLengthLabel => 'Slot length (minutes)';

  @override
  String get scheduleSavedMessage => 'Schedule saved';

  @override
  String get noWorkingDaysNote =>
      'Turn on at least one day so this doctor has bookable slots.';

  @override
  String get couldNotLoadSchedule => 'Could not load the schedule.';

  @override
  String get openDaysLabel => 'Open days';

  @override
  String get openTimeLabel => 'Opens';

  @override
  String get closeTimeLabel => 'Closes';

  @override
  String get clinicHoursSaved => 'Clinic hours updated.';

  @override
  String bookedOn(String date) {
    return 'Booked $date';
  }

  @override
  String get scheduleAVisitTitle => 'Schedule a visit';

  @override
  String get couldNotLoadDepartments => 'Could not load departments.';

  @override
  String get stepDepartment => 'Department';

  @override
  String get stepDoctor => 'Doctor';

  @override
  String get stepReasonForVisit => 'Reason for visit';

  @override
  String get stepReasonShort => 'Reason';

  @override
  String get stepDateTime => 'Date & time';

  @override
  String get whoIsThisFor => 'Who is this for?';

  @override
  String get myself => 'Myself';

  @override
  String bookedForNotice(String name) {
    return 'This visit will be booked for $name.';
  }

  @override
  String stepProgress(int step, int total, String label) {
    return 'Step $step of $total · $label';
  }

  @override
  String get couldNotLoadDoctors => 'Could not load doctors';

  @override
  String get noDoctorsListed => 'No doctors listed for this department yet.';

  @override
  String get findingSoonestOpening => 'Finding the soonest opening…';

  @override
  String soonestOpeningAt(String relDay, String date) {
    return 'Soonest opening: $relDay, $date';
  }

  @override
  String get couldNotLoadTimes => 'Could not load times.';

  @override
  String get noOpenTimesThatDay => 'No open times that day. Try another date.';

  @override
  String get recommendedSection => 'Recommended';

  @override
  String get allOpenTimesSection => 'All open times';

  @override
  String get appointmentBooked => 'Appointment booked';

  @override
  String get reviewAndConfirm => 'Review & confirm';

  @override
  String get rowLabelFor => 'For';

  @override
  String get rowLabelWhen => 'When';

  @override
  String get confirmBookingButton => 'Confirm booking';

  @override
  String get backButton => 'Back';

  @override
  String get couldNotLoadMedications => 'Could not load medications.';

  @override
  String get noMedicationsOnRecord => 'No medications on record.';

  @override
  String get currentSectionLabel => 'Current';

  @override
  String get pastSectionLabel => 'Past';

  @override
  String medDoseFrom(String date) {
    return 'from $date';
  }

  @override
  String medDoseTo(String date) {
    return 'to $date';
  }

  @override
  String get imagingTitle => 'Imaging';

  @override
  String get couldNotLoadImaging => 'Could not load your imaging results.';

  @override
  String get noImagingResultsYet =>
      'No imaging results yet.\nX-rays, scans and ultrasounds show up here after a study.';

  @override
  String get reportPdfLabel => 'Report PDF';

  @override
  String get recordTitle => 'Record';

  @override
  String get couldNotLoadRecord => 'Could not load this record.';

  @override
  String fromYourVisitOn(String date) {
    return 'From your visit on $date';
  }

  @override
  String get referralLetterLabel => 'Referral letter';

  @override
  String get resultsSection => 'Results';

  @override
  String get extractedTextSection => 'Extracted text';

  @override
  String get labColumnAnalyte => 'Analyte';

  @override
  String get labColumnValue => 'Value';

  @override
  String get labColumnReference => 'Reference';

  @override
  String get recordsTitle => 'Records';

  @override
  String get timelineSegment => 'Timeline';

  @override
  String get medicationsSegment => 'Medication';

  @override
  String get billsSegment => 'Bills';

  @override
  String get vitalSignsReportLabel => 'Vital signs report';

  @override
  String get allergiesLabel => 'Allergies';

  @override
  String get importPdfAction => 'Import PDF';

  @override
  String get importRecordTitle => 'Import a document';

  @override
  String get importRecordSubtitle =>
      'Bring in a lab result or report from outside the clinic.';

  @override
  String get chooseFileAction => 'Choose a PDF';

  @override
  String get changeFileAction => 'Choose a different PDF';

  @override
  String get recordTypeLabel => 'Type';

  @override
  String get extractedTextPreviewLabel => 'Extracted text';

  @override
  String get extractingPdfMessage => 'Reading the PDF…';

  @override
  String get pdfImportFailedError =>
      'Could not read that PDF. Try a different file.';

  @override
  String get pdfTooLargeError =>
      'That PDF is larger than 20 MB. Choose a smaller file.';

  @override
  String get importedRecordSavedMessage => 'Added to your health records';

  @override
  String get saveRecordAction => 'Save to records';

  @override
  String get couldNotLoadRecords => 'Could not load your records.';

  @override
  String get nothingMatchesFilters => 'Nothing matches these filters yet.';

  @override
  String get searchRecordsHint => 'Search records';

  @override
  String get filterVisits => 'Visits';

  @override
  String get filterLabs => 'Labs';

  @override
  String get filterPrescriptions => 'Prescriptions';

  @override
  String get filterVaccinations => 'Vaccinations';

  @override
  String get filterReferrals => 'Referrals';

  @override
  String get flaggedByAi => 'flagged by AI';

  @override
  String get vitalsRecordedTitle => 'Vitals recorded';

  @override
  String get vitalsTitle => 'Vitals';

  @override
  String get couldNotLoadVitals => 'Could not load vitals.';

  @override
  String get noVitalsRecordedYet =>
      'No vitals recorded yet.\nBook a visit to get your first reading.';

  @override
  String get chartBloodPressure => 'Blood pressure';

  @override
  String get chartWeight => 'Weight';

  @override
  String get chartGlucose => 'Glucose';

  @override
  String get seriesSystolic => 'Systolic';

  @override
  String get seriesDiastolic => 'Diastolic';

  @override
  String get recentReadingsSection => 'Recent readings';

  @override
  String get couldNotCreateDocument => 'Could not create the document.';

  @override
  String get couldNotLoadInvoices => 'Could not load your invoices.';

  @override
  String get noInvoicesYet =>
      'No invoices yet.\nBills for your visits will appear here.';

  @override
  String get openSectionLabel => 'Open';

  @override
  String get historyLabel => 'History';

  @override
  String get outstandingBalance => 'Outstanding balance';

  @override
  String get allSettled => 'All settled';

  @override
  String openInvoicesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count open invoices',
      one: '$count open invoice',
    );
    return '$_temp0';
  }

  @override
  String overdueAmount(String amount) {
    return '$amount overdue';
  }

  @override
  String issuedOn(String date) {
    return 'Issued $date';
  }

  @override
  String get subtotalLabel => 'Subtotal';

  @override
  String taxLabel(String rate) {
    return 'Tax ($rate%)';
  }

  @override
  String get totalLabel => 'Total';

  @override
  String wasDueOn(String date) {
    return 'Was due $date';
  }

  @override
  String dueOn(String date) {
    return 'Due $date';
  }

  @override
  String paidOn(String date) {
    return 'Paid $date';
  }

  @override
  String payAmountButton(String amount) {
    return 'Pay $amount';
  }

  @override
  String get payInvoiceTitle => 'Pay invoice';

  @override
  String amountDue(String amount) {
    return '$amount due';
  }

  @override
  String get payWithLabel => 'Pay with';

  @override
  String get demoPaymentNote =>
      'Demo payment — card details are checked on this device and never stored or sent anywhere.';

  @override
  String get nameOnCardLabel => 'Name on card';

  @override
  String get enterNameOnCard => 'Enter the name on the card';

  @override
  String get cardNumberLabel => 'Card number';

  @override
  String get enterFullCardNumber => 'Enter a full card number';

  @override
  String get cardNumberInvalid => 'That card number is not valid';

  @override
  String get expiryLabel => 'Expiry';

  @override
  String get monthRange => 'Month must be 01–12';

  @override
  String get cardExpired => 'Card has expired';

  @override
  String get digitsRange => '3–4 digits';

  @override
  String get enterSecurityCode => 'Enter the 3–4 digit security code.';

  @override
  String get paymentReceived => 'Payment received';

  @override
  String cardExpiredOn(String expiry) {
    return 'Expired $expiry';
  }

  @override
  String cardExpiresOn(String expiry) {
    return 'Expires $expiry';
  }

  @override
  String get payWithDifferentCard => 'Pay with a different card';

  @override
  String get securityCodeHelper => 'The 3–4 digits on the back of the card';

  @override
  String get savedCardsLabel => 'Saved cards';

  @override
  String get addCardButton => 'Add card';

  @override
  String get couldNotLoadCards => 'Could not load cards.';

  @override
  String get noCardsSavedYet => 'No cards saved yet.';

  @override
  String get transactionHistoryLabel => 'Transaction history';

  @override
  String get noPaymentsYet => 'No payments yet.';

  @override
  String get defaultChip => 'Default';

  @override
  String get setDefaultButton => 'Set default';

  @override
  String get removeCardTooltip => 'Remove card';

  @override
  String get removeCardTitle => 'Remove card?';

  @override
  String removeCardMessage(String brand, String last4) {
    return '$brand ····$last4 will be removed.';
  }

  @override
  String get removeButton => 'Remove';

  @override
  String get addACardTitle => 'Add a card';

  @override
  String get saveCardButton => 'Save card';

  @override
  String get cardSavedNote =>
      'Only the last 4 digits and expiry are saved — never the full number or CVC.';

  @override
  String get expiredSuffix => 'expired';

  @override
  String get paymentsTitle => 'Payments';

  @override
  String get walletBalanceLabel => 'Wallet balance';

  @override
  String get topUpButton => 'Top up';

  @override
  String get topUpWalletTitle => 'Top up wallet';

  @override
  String get topUpAmountLabel => 'Amount';

  @override
  String get enterTopUpAmount => 'Enter an amount';

  @override
  String get topUpAmountTooSmall => 'Enter an amount greater than zero.';

  @override
  String get walletTopUpNote =>
      'This is a demo top-up — no real money moves, and the balance is stored on this device only.';

  @override
  String topUpAmountButton(String amount) {
    return 'Top up $amount';
  }

  @override
  String get walletToppedUpMessage => 'Wallet topped up';

  @override
  String get payWithWalletLabel => 'Wallet balance';

  @override
  String walletBalanceAvailable(String amount) {
    return '$amount available';
  }

  @override
  String get insufficientWalletBalanceHint =>
      'Not enough balance to cover this invoice';

  @override
  String get walletBalancePaidMessage => 'Paid from wallet balance';

  @override
  String get markAllReadButton => 'Mark all read';

  @override
  String get couldNotLoadNotifications => 'Could not load your notifications.';

  @override
  String get allCaughtUpMessage => 'You\'re all caught up.\nNothing new here.';

  @override
  String get last24HoursSection => 'Last 24 hours';

  @override
  String get earlierSection => 'Earlier';

  @override
  String get openButton => 'Open';

  @override
  String get onlineStatus => 'Online';

  @override
  String get askAboutAppHint => 'Ask about the app…';

  @override
  String get openCareNavigator => 'Open Care Navigator';

  @override
  String get hideCareNavigator => 'Hide Care Navigator';

  @override
  String get showCareNavigator => 'Show Care Navigator';

  @override
  String get careNavigatorGreeting =>
      'Hi! Ask me how to find something in the app, or attach a document issued by MyHealth and I\'ll explain it in simple words.';

  @override
  String get taskBoardTitle => 'Task board';

  @override
  String get couldNotLoadTasks => 'Could not load tasks.';

  @override
  String get noOpenTasksMessage =>
      'No open tasks. Run a panel scan from the dashboard.';

  @override
  String priorityBlendNote(int pct) {
    return 'Priority blends the rule score $pct% with the AI score.';
  }

  @override
  String get tasksReprioritised => 'Tasks re-prioritised.';

  @override
  String get prioritiseButton => 'Prioritise';

  @override
  String get startAction => 'Start';

  @override
  String get completeAction => 'Complete';

  @override
  String get dismissAction => 'Dismiss';

  @override
  String ruleScoreTag(String score) {
    return 'rule $score';
  }

  @override
  String aiScoreTag(String score) {
    return 'AI $score';
  }

  @override
  String dueTag(String relDay) {
    return 'due $relDay';
  }

  @override
  String get taskKindFollowUpShort => 'Follow-up';

  @override
  String get taskKindAbnormalLabShort => 'Abnormal lab';

  @override
  String get taskKindReferralShort => 'Referral';

  @override
  String get homeHealthCareTitle => 'Home health care';

  @override
  String get requestAVisitButton => 'Request a visit';

  @override
  String get couldNotLoadHomeVisitRequests => 'Could not load your requests.';

  @override
  String get noHomeVisitRequestsMessage =>
      'No home-visit requests.\nAsk for a clinician to visit you at home when getting to the clinic is hard.';

  @override
  String preferredOn(String date) {
    return 'Preferred $date';
  }

  @override
  String clinicNote(String note) {
    return 'Clinic: $note';
  }

  @override
  String get cancelRequestButton => 'Cancel request';

  @override
  String get requestAHomeVisitTitle => 'Request a home visit';

  @override
  String get homeAddressLabel => 'Home address';

  @override
  String get homeAddressHint => 'Building, road, block, area';

  @override
  String get whyHomeVisitNeededLabel => 'Why is a home visit needed?';

  @override
  String get departmentOptionalLabel => 'Department (optional)';

  @override
  String get notSureOption => 'Not sure';

  @override
  String preferredDateLabel(String date) {
    return 'Preferred date: $date';
  }

  @override
  String get sendRequestButton => 'Send request';

  @override
  String get requestSentToClinic => 'Request sent to the clinic.';

  @override
  String get clinicWillConfirmNote =>
      'The clinic will confirm a time or follow up with you.';

  @override
  String get homeVisitsTitle => 'Home visits';

  @override
  String get couldNotLoadQueue => 'Could not load the queue.';

  @override
  String preferredAndRequestedOn(String preferred, String requested) {
    return 'Preferred $preferred  ·  requested $requested';
  }

  @override
  String noteLabel(String note) {
    return 'Note: $note';
  }

  @override
  String get scheduleButton => 'Schedule';

  @override
  String get declineButton => 'Decline';

  @override
  String get markCompletedButton => 'Mark completed';

  @override
  String get scheduleThisVisitTitle => 'Schedule this visit';

  @override
  String get declineThisRequestTitle => 'Decline this request';

  @override
  String get scheduleHint => 'e.g. Nurse will visit Tue 10:00';

  @override
  String get declineHint => 'Reason the request was declined';

  @override
  String get couldNotLoadCertificates => 'Could not load your certificates.';

  @override
  String get noSickLeaveCertificatesMessage =>
      'No sick-leave certificates.\nYour doctor can issue one after a visit.';

  @override
  String get activeChip => 'Active';

  @override
  String dateRangeDays(String from, String to, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '$days day',
    );
    return '$from – $to  ·  $_temp0';
  }

  @override
  String get certificatePdfLabel => 'Certificate PDF';

  @override
  String get newMessageButton => 'New message';

  @override
  String get couldNotLoadMessages => 'Could not load your messages.';

  @override
  String get onceSeenDoctorMessage =>
      'Once you have seen a doctor you can message them here.';

  @override
  String get noConversationsYetMessage =>
      'No conversations yet.\nTap \"New message\" to ask a non-urgent question.';

  @override
  String get yourDoctorFallback => 'Your doctor';

  @override
  String get openPatientChartTooltip => 'Open patient chart';

  @override
  String get couldNotLoadConversation => 'Could not load this conversation.';

  @override
  String get noMessagesYet => 'No messages yet.';

  @override
  String get sendNonUrgentQuestionMessage =>
      'Send your doctor a non-urgent question.\nFor emergencies, call your clinic.';

  @override
  String get writeMessageHint => 'Write a message';

  @override
  String get youPrefix => 'You: ';

  @override
  String get messagesTitle => 'Messages';

  @override
  String get couldNotLoadInbox => 'Could not load your inbox.';

  @override
  String get noPatientMessages => 'No patient messages.';

  @override
  String get somethingIsBrokenOption => 'Something is broken';

  @override
  String get sendFeedbackTitle => 'Send feedback';

  @override
  String get feedbackIntroText =>
      'Tell the team what is working, what is not, or what you wish the app did.';

  @override
  String get aboutLabel => 'About';

  @override
  String get yourMessageLabel => 'Your message';

  @override
  String get sendButton => 'Send';

  @override
  String get feedbackThanksMessage =>
      'Thanks — your feedback was sent to the team.';

  @override
  String get nutritionTitle => 'Nutrition estimates';

  @override
  String get calculatorSegment => 'Calculator';

  @override
  String get mealPlanSegment => 'Example split';

  @override
  String get foodsSegment => 'Foods';

  @override
  String get aboutYouSection => 'About you';

  @override
  String get ageLabel => 'Age';

  @override
  String get sexLabel => 'Sex';

  @override
  String get weightKgLabel => 'Weight (kg)';

  @override
  String get heightCmLabel => 'Height (cm)';

  @override
  String get activityLabel => 'Activity';

  @override
  String get activitySedentary => 'Sedentary';

  @override
  String get activityLightlyActive => 'Lightly active (1–3 days/wk)';

  @override
  String get activityModeratelyActive => 'Moderately active (3–5 days/wk)';

  @override
  String get activityVeryActive => 'Very active (6–7 days/wk)';

  @override
  String get activityExtraActive => 'Extra active (physical job)';

  @override
  String get goalLabel => 'Goal';

  @override
  String get goalMaintain => 'Maintain weight';

  @override
  String get goalLose => 'Lose weight';

  @override
  String get goalGain => 'Gain weight';

  @override
  String get weeklyRateLabel => 'Weekly rate';

  @override
  String get weeklyRate025 => '0.25 kg / week';

  @override
  String get weeklyRate05 => '0.5 kg / week';

  @override
  String get weeklyRate10 => '1.0 kg / week';

  @override
  String get calculateTargetsButton => 'Calculate estimate';

  @override
  String get preferencesSection => 'Preferences';

  @override
  String get macroSplitNote =>
      'An estimated split, not a clinically prescribed target.';

  @override
  String get presetBalanced => 'Balanced';

  @override
  String get presetLowFat => 'Low fat';

  @override
  String get presetLowCarb => 'Low carb';

  @override
  String get presetHighCarb => 'High carb';

  @override
  String get presetHighProtein => 'High protein';

  @override
  String get dailyTargetsSection => 'Daily targets';

  @override
  String get macroCalories => 'Calories';

  @override
  String get macroProtein => 'Protein';

  @override
  String get macroCarbs => 'Carbs';

  @override
  String get macroFat => 'Fat';

  @override
  String get macroSugar => 'Sugar';

  @override
  String get macroSatFat => 'Sat. fat';

  @override
  String get unitKcalPerDay => 'kcal / day';

  @override
  String get unitPerDay => 'per day';

  @override
  String get unitDailyCap => 'daily cap';

  @override
  String bmrTdeeNote(int bmr, int tdee) {
    return 'BMR $bmr kcal · TDEE $tdee kcal. A guide only — your clinician can tailor this to your care.';
  }

  @override
  String get searchFoodsHint => 'Search foods';

  @override
  String get allCategoriesChip => 'All';

  @override
  String itemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '$count item',
    );
    return '$_temp0';
  }

  @override
  String get noFoodsMatch => 'No foods match that search.';

  @override
  String servingLabel(String value) {
    return 'Serving $value';
  }

  @override
  String get also => 'Also';

  @override
  String containsAllergens(String list) {
    return 'Contains: $list';
  }

  @override
  String get includeDessertTitle => 'Include a dessert';

  @override
  String get includeDessertSubtitle =>
      'Splits the day into four meals instead of three';

  @override
  String get buildMyDayButton => 'Build my day';

  @override
  String get runCalculatorFirstNote =>
      'Run the Calculator first — then your calorie and macro goal is split across the meals here.';

  @override
  String get yourDayTitle => 'Your day';

  @override
  String get mealBreakfast => 'Breakfast';

  @override
  String get mealLunch => 'Lunch';

  @override
  String get mealDinner => 'Dinner';

  @override
  String get mealDessert => 'Dessert';

  @override
  String get switchToLightMode => 'Switch to light mode';

  @override
  String get switchToDarkMode => 'Switch to dark mode';

  @override
  String get profileTooltip => 'Profile';

  @override
  String get setYourAvailabilityTooltip => 'Set your availability';

  @override
  String get couldNotUpdatePresence => 'Could not update your presence.';

  @override
  String get panelAnalyticsTitle => 'My statistics';

  @override
  String get couldNotComputeAnalytics => 'Could not compute analytics.';

  @override
  String lastNDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Last $days days',
      one: 'Last $days day',
    );
    return '$_temp0';
  }

  @override
  String get noShowRateLabel => 'No-show rate';

  @override
  String noShowRateCaption(int kept, int total) {
    return '$kept of $total visits missed';
  }

  @override
  String get cancellationRateLabel => 'Cancellation rate';

  @override
  String cancelledCaption(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cancelled',
      one: '$count cancelled',
    );
    return '$_temp0';
  }

  @override
  String get completedLabel => 'Completed';

  @override
  String perDayCaption(String value) {
    return '$value per day';
  }

  @override
  String get upcomingLabel => 'Upcoming';

  @override
  String get bookedOrConfirmedCaption => 'booked or confirmed';

  @override
  String get staffDirectoryTitle => 'Staff directory';

  @override
  String get couldNotLoadStaffDirectory =>
      'Could not load the staff directory.';

  @override
  String get noStaffOnRecord => 'No staff on record.';

  @override
  String cliniciansCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clinicians',
      one: '$count clinician',
    );
    return '$_temp0';
  }

  @override
  String get myActivityTitle => 'My activity';

  @override
  String get recordsTab => 'Records';

  @override
  String get prescriptionsTab => 'Prescriptions';

  @override
  String get couldNotLoadYourRecords => 'Could not load your records.';

  @override
  String get noRecordsAuthoredYet => 'You have not authored any records yet.';

  @override
  String get couldNotLoadYourPrescriptions =>
      'Could not load your prescriptions.';

  @override
  String get noPrescriptionsIssuedYet =>
      'You have not issued any prescriptions yet.';

  @override
  String get currentMedicationChip => 'Active';

  @override
  String get yourShiftHeader => 'Your shift';

  @override
  String get quickActionsHeader => 'Quick actions';

  @override
  String get todaysQueueHeader => 'Today’s queue';

  @override
  String get scheduleAction => 'Schedule';

  @override
  String get riskFlagsHeader => 'Risk flags';

  @override
  String get patientsAction => 'Patients';

  @override
  String get tasksHeader => 'Tasks';

  @override
  String get taskBoardAction => 'Task board';

  @override
  String departmentWalkInsHeader(int count) {
    return 'Department walk-ins ($count)';
  }

  @override
  String get yourQueueIsClear => 'Your queue is clear';

  @override
  String get nobodyWaitingOpenWeek =>
      'Nobody waiting — open your week to plan ahead';

  @override
  String nextPatientLabel(String who) {
    return 'Next · $who';
  }

  @override
  String get todayLabel => 'Today';

  @override
  String get inQueueLabel => 'In queue';

  @override
  String get openFlagsLabel => 'Open flags';

  @override
  String get couldNotLoadYourQueue => 'Could not load your queue.';

  @override
  String get nobodyWaitingQueueClear => 'Nobody waiting — your queue is clear.';

  @override
  String get moreActionsTooltip => 'More actions';

  @override
  String get openChartAction => 'Open chart';

  @override
  String get addNoteAction => 'Add note';

  @override
  String get transferVisitAction => 'Transfer visit';

  @override
  String get cancelVisitAction => 'Cancel visit';

  @override
  String get markNoShowAction => 'Mark no-show';

  @override
  String get cancelThisVisitTitle => 'Cancel this visit?';

  @override
  String get patientWillNeedToRebook => 'The patient will need to rebook.';

  @override
  String get markAsNoShowTitle => 'Mark as no-show?';

  @override
  String get recordsPatientDidNotAttend =>
      'This records that the patient did not attend.';

  @override
  String get checkedInLabel => 'checked in';

  @override
  String get couldNotLoadRiskFlags => 'Could not load risk flags.';

  @override
  String get noOpenRiskFlagsRunScan =>
      'No open risk flags. Run a panel scan to refresh.';

  @override
  String get acknowledgeTooltip => 'Acknowledge';

  @override
  String moreOnPatientsTab(int count) {
    return '+$count more on the Patients tab';
  }

  @override
  String get noOpenTasksRunScan =>
      'No open tasks. Run a panel scan from Quick actions.';

  @override
  String get markDoneTooltip => 'Mark done';

  @override
  String get newNoteAction => 'New note';

  @override
  String get addClinicalNoteForTitle => 'Add a clinical note for…';

  @override
  String get prescribeAction => 'Prescribe';

  @override
  String get prescribeForTitle => 'Prescribe for…';

  @override
  String get labResultAction => 'Lab result';

  @override
  String get enterLabResultForTitle => 'Enter a lab result for…';

  @override
  String get aiScribeAction => 'AI Scribe';

  @override
  String get scribeVisitNoteForTitle => 'Scribe a visit note for…';

  @override
  String get patientSummaryAction => 'Patient summary';

  @override
  String get summariseTitle => 'Summarise…';

  @override
  String get patientLookupAction => 'Patient lookup';

  @override
  String messagesActionWithCount(int n) {
    return 'Messages ($n)';
  }

  @override
  String get panelScanAction => 'Panel scan';

  @override
  String get scanningPanelForRisks => 'Scanning the panel for risks…';

  @override
  String panelScanCompleteFlags(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Panel scan complete — $count open flags.',
      one: 'Panel scan complete — $count open flag.',
    );
    return '$_temp0';
  }

  @override
  String get searchByNameOrNationalId => 'Search by name or national ID';

  @override
  String get couldNotLoadPatients => 'Could not load patients.';

  @override
  String get noPatientsMatchSearch => 'No patients match that search.';

  @override
  String idLabel(String id) {
    return 'ID $id';
  }

  @override
  String get transferAVisitTitle => 'Transfer a visit';

  @override
  String get reassignVisitNote =>
      'Reassign a visit from today to another clinician. It returns to \"booked\" so they can re-accept it.';

  @override
  String get nothingInQueueToTransfer => 'Nothing in your queue to transfer.';

  @override
  String get visitLabel => 'Visit';

  @override
  String get couldNotLoadDirectory => 'Could not load the directory.';

  @override
  String get transferToLabel => 'Transfer to';

  @override
  String get visitTransferred => 'Visit transferred.';

  @override
  String get compressTheDay => 'Compress the day';

  @override
  String get expandTheDay => 'Expand the day';

  @override
  String get previousDayTooltip => 'Previous day';

  @override
  String get nextDayTooltip => 'Next day';

  @override
  String get previousTooltip => 'Previous';

  @override
  String get nextLabel => 'Next';

  @override
  String get onboardingPage1Title => 'Your health at a glance';

  @override
  String get onboardingPage1Body =>
      'AI-summarised labs, records and vitals turn into one clear picture of how you\'re doing.';

  @override
  String get onboardingPage2Title => 'Book the right appointment, faster';

  @override
  String get onboardingPage2Body =>
      'Risk-ranked booking gets you to the right specialist without the back-and-forth.';

  @override
  String get onboardingPage3Title => 'One app, your whole care team';

  @override
  String get onboardingPage3Body =>
      'Patients, staff and admins share one app, so everyone stays on the same page.';

  @override
  String get onboardingSkip => 'Skip';

  @override
  String get onboardingGetStarted => 'Get started';

  @override
  String get couldNotLoadYourCalendar => 'Could not load your calendar.';

  @override
  String get nothingBookedThisDay => 'Nothing booked on this day.';

  @override
  String get todaysQueueCaps => 'TODAY\'S QUEUE';

  @override
  String waitingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count waiting',
      one: '$count waiting',
    );
    return '$_temp0';
  }

  @override
  String get tapPatientOrPressNext => 'Tap a patient, or press Next to begin.';

  @override
  String get lastPatientInQueue => 'Last patient in the queue';

  @override
  String nowLabel(String name) {
    return 'Now: $name';
  }

  @override
  String get noMorePatients => 'No more patients';

  @override
  String reasonLabel(String reason) {
    return 'Reason: $reason';
  }

  @override
  String ageYearsAbbrev(int age) {
    String _temp0 = intl.Intl.pluralLogic(
      age,
      locale: localeName,
      other: '$age yrs',
      one: '$age yr',
    );
    return '$_temp0';
  }

  @override
  String allergiesInlineLabel(String list) {
    return 'Allergies: $list';
  }

  @override
  String get couldNotLoadYourProfile => 'Could not load your profile.';

  @override
  String get accountSubtitle => 'Specialty, department, licence';

  @override
  String get myActivitySubtitle => 'Notes and prescriptions you have authored';

  @override
  String get staffDirectorySubtitle =>
      'Clinicians, specialties and live presence';

  @override
  String get panelAnalyticsSubtitle =>
      'Patients, sick leaves, prescriptions and attendance';

  @override
  String get preferencesSubtitle => 'Theme, text size, language, alerts';

  @override
  String get resetPasswordTitle => 'Reset your password';

  @override
  String get enterEmailOrNationalId => 'Enter your email or national ID.';

  @override
  String get forgotPasswordQuestion => 'Forgot your password?';

  @override
  String get forgotPasswordBody =>
      'Enter the email or national ID on your account. If it matches, we’ll email you a one-time code to set a new password.';

  @override
  String get emailOrNationalIdLabel => 'Email or national ID';

  @override
  String get continueButton => 'Continue';

  @override
  String get backToSignIn => 'Back to sign in';

  @override
  String get setNewPasswordTitle => 'Set a new password';

  @override
  String get startFromForgotPasswordNote =>
      'Start from the \"Forgot password\" screen so we know which account to reset.';

  @override
  String get newPasswordTitle => 'New password';

  @override
  String get newPasswordLabel => 'New password (8+ characters)';

  @override
  String get atLeast8Characters => 'At least 8 characters';

  @override
  String get confirmNewPasswordLabel => 'Confirm new password';

  @override
  String get passwordsDoNotMatch => 'Passwords do not match';

  @override
  String get updatePasswordButton => 'Update password';

  @override
  String get passwordUpdatedSnackbar =>
      'Password updated — sign in with your new password.';

  @override
  String get aiHealthSummaryTitle => 'AI health summary';

  @override
  String get regenerateTooltip => 'Regenerate';

  @override
  String regeneratedAt(String when) {
    return 'Regenerated $when';
  }

  @override
  String couldNotGenerateSummary(String error) {
    return 'Could not generate a summary.\n$error';
  }

  @override
  String get thingsToCheckHeader => 'Things to check';

  @override
  String get trendsHeader => 'Trends';

  @override
  String get keyEventsHeader => 'Key events';

  @override
  String generatedMeta(String when, String model, String version) {
    return 'Generated $when  ·  $model  ·  $version';
  }

  @override
  String get aiClinicalScribeTitle => 'AI Clinical Scribe';

  @override
  String get visitNoteTitle => 'Visit note';

  @override
  String visitNoteWithPatient(String name) {
    return 'Visit note · $name';
  }

  @override
  String get dictationLabel => 'Dictation';

  @override
  String get dictationHint =>
      'Type or paste your visit notes in plain language — the scribe will structure them.';

  @override
  String get structuringEllipsis => 'Structuring…';

  @override
  String get structureWithAi => 'Structure with AI';

  @override
  String get structuredNoteHeader => 'Structured note';

  @override
  String get chiefComplaintLabel => 'Chief complaint';

  @override
  String get hpiLabel => 'History of present illness';

  @override
  String get assessmentLabel => 'Assessment';

  @override
  String get planLabel => 'Plan';

  @override
  String get suggestedIcdNote => 'Suggested ICD-10 — confirm before coding';

  @override
  String get saveAsVisitNote => 'Save as visit note';

  @override
  String get savedToPatientRecord => 'Saved to the patient record.';

  @override
  String get clinicalNoteFallbackTitle => 'Clinical note';

  @override
  String get patientChartFallbackTitle => 'Patient chart';

  @override
  String get aiSummaryTooltip => 'AI summary';

  @override
  String get couldNotLoadThisPatient => 'Could not load this patient.';

  @override
  String get recentVitalsHeader => 'Recent vitals';

  @override
  String get couldNotLoadMedicationsChart => 'Could not load medications';

  @override
  String get noActiveMedications => 'No active medications';

  @override
  String get noVitalsOnRecord => 'No vitals on record';

  @override
  String get couldNotLoadTimelineChart => 'Could not load timeline';

  @override
  String get noRecordsYet => 'No records yet';

  @override
  String get addClinicalNoteAction => 'Add clinical note';

  @override
  String get aiScribeANoteAction => 'AI Scribe a note';

  @override
  String get prescribeMedicationAction => 'Prescribe medication';

  @override
  String get enterLabResultAction => 'Enter lab result';

  @override
  String get labResultFallbackTitle => 'Lab result';

  @override
  String get issueSickLeaveAction => 'Request sick leave';

  @override
  String get titleLabel => 'Title';

  @override
  String get noteFieldLabel => 'Note';

  @override
  String get noteAdded => 'Note added.';

  @override
  String get medicationNameLabel => 'Medication name';

  @override
  String get doseOptionalLabel => 'Dose (optional)';

  @override
  String get frequencyOptionalLabel => 'Frequency (optional)';

  @override
  String get medicationPrescribed => 'Medication prescribed.';

  @override
  String get panelTitleLabel => 'Panel / title';

  @override
  String get analyteLabel => 'Analyte';

  @override
  String get valueLabel => 'Value';

  @override
  String get unitLabel => 'Unit';

  @override
  String get refLowLabel => 'Ref low';

  @override
  String get refHighLabel => 'Ref high';

  @override
  String get labResultRecorded => 'Lab result recorded.';

  @override
  String get reasonDiagnosisLabel => 'Reason / diagnosis';

  @override
  String get acuteViralIllnessHint => 'e.g. Acute viral illness';

  @override
  String fromDateLabel(String date) {
    return 'From: $date';
  }

  @override
  String toDateLabel(String date) {
    return 'To: $date';
  }

  @override
  String get notesOptionalLabel => 'Notes (optional)';

  @override
  String get certificateIssued => 'Sent to the admin for approval.';

  @override
  String daysCountPlain(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '$days day',
    );
    return '$_temp0';
  }

  @override
  String get saveButton => 'Save';

  @override
  String get addButton => 'Add';

  @override
  String get consultationFallbackTitle => 'Consultation';

  @override
  String get couldNotLoadThisAppointment => 'Could not load this appointment.';

  @override
  String get couldNotLoadThePatient => 'Could not load the patient.';

  @override
  String get clinicalNoteHeader => 'Clinical note';

  @override
  String get historyExamHint => 'History, examination, assessment, plan…';

  @override
  String get openAiScribeAction => 'Open AI Scribe';

  @override
  String get noMedicationsAdded => 'No medications added.';

  @override
  String get removeTooltip => 'Remove';

  @override
  String get addMedicationAction => 'Add medication';

  @override
  String get editMedicationAction => 'Edit medication';

  @override
  String get referralHeader => 'Referral';

  @override
  String get referralRequestedAwaitingAdmin =>
      'Referral requested — awaiting admin';

  @override
  String get requestAReferralAction => 'Request a referral';

  @override
  String get visitSummaryOptionalLabel => 'Visit summary (optional)';

  @override
  String get visitSummaryHint => 'One line — the outcome of this visit';

  @override
  String get completeConsultationAction => 'Complete consultation';

  @override
  String get addNoteMedOrReferralFirst =>
      'Add a note, a medication or a referral request first.';

  @override
  String get referralRequestedSnackbar => 'Referral requested.';

  @override
  String get completeConsultationTitle => 'Complete consultation?';

  @override
  String get completeConsultationBody =>
      'The note and any medications will be saved to the patient record and the visit will be closed.';

  @override
  String get consultationCompletedSnackbar => 'Consultation completed.';

  @override
  String get patientCalledInNote => 'Patient has been called in.';

  @override
  String get callPatientAction => 'Call patient';

  @override
  String get patientCalledSnackbar => 'Patient called.';

  @override
  String get callPatientAgainAction => 'Call again';

  @override
  String patientCalledAtNote(String time) {
    return 'Patient called at $time.';
  }

  @override
  String patientCalledTimesNote(int count, String time) {
    return 'Patient called $count times · last at $time.';
  }

  @override
  String get patientArrivedAction => 'Patient arrived';

  @override
  String get consultationStartedSnackbar => 'Consultation started.';

  @override
  String get markedAsNoShowSnackbar => 'Marked as no-show.';

  @override
  String get patientNotShownAction => 'Patient not shown';

  @override
  String get consultationCompletedHeader => 'Consultation completed';

  @override
  String get adminWillDecideReferralNote =>
      'The admin will decide whether this is a department or an external referral, and where.';

  @override
  String get clinicalReasonForReferralLabel => 'Clinical reason for referral';

  @override
  String get adminStatusAvailable => 'Available';

  @override
  String get adminStatusMeeting => 'In a meeting';

  @override
  String get adminStatusAway => 'Away';

  @override
  String get adminStatusOff => 'Off';

  @override
  String get accountSubtitleAdmin => 'Name, email, member since';

  @override
  String get auditLogTitle => 'Audit log';

  @override
  String get auditLogSubtitle => 'Everything that has changed, newest first';

  @override
  String get systemAnalyticsTitle => 'System analytics';

  @override
  String get systemAnalyticsSubtitle =>
      'Headline counts, no-show and utilisation';

  @override
  String get capacityForecastTitle => 'Historical demand';

  @override
  String get capacityForecastSubtitle =>
      'Busiest hours and where demand outruns supply';

  @override
  String get aiSettingsTitle => 'AI settings';

  @override
  String get aiSettingsSubtitle => 'Features, mock mode, API key';

  @override
  String get aiActivityTitle => 'AI activity';

  @override
  String get aiActivitySubtitle =>
      'Which surface answered, live model or fallback';

  @override
  String get preferencesSubtitleAdmin =>
      'Theme, text size, language, alerts, sounds';

  @override
  String get nameLabel => 'Name';

  @override
  String get emailLabel => 'Email';

  @override
  String get roleLabel => 'Role';

  @override
  String get phoneLabel => 'Phone';

  @override
  String get feedbackTitle => 'Feedback';

  @override
  String get allFilterChip => 'All';

  @override
  String get couldNotLoadFeedback => 'Could not load feedback.';

  @override
  String get noFeedbackInView => 'No feedback in this view.';

  @override
  String get anonymousFallback => 'Anonymous';

  @override
  String get reopenAction => 'Re-open';

  @override
  String get markResolvedAction => 'Mark resolved';

  @override
  String get couldNotLoadAuditLog => 'Could not load the audit log.';

  @override
  String get noAuditEntriesYet => 'No audit entries yet.';

  @override
  String byActorLabel(String actor) {
    return 'by $actor';
  }

  @override
  String get couldNotLoadAiLog => 'Could not load the AI log.';

  @override
  String get noAiActivityRecordedYet => 'No AI activity recorded yet.';

  @override
  String aiCallsSummary(int total, int live, int offline) {
    return '$total calls · $live via the live model · $offline offline';
  }

  @override
  String get liveModelLabel => 'live model';

  @override
  String get offlineLabel => 'offline';

  @override
  String get directoryHeader => 'Directory';

  @override
  String get couldNotLoadSystemStats => 'Could not load system stats.';

  @override
  String get staffCountLabel => 'Staff';

  @override
  String get adminsLabel => 'Admins';

  @override
  String get departmentsLabel => 'Departments';

  @override
  String get openRiskFlagsLabel => 'Open risk flags';

  @override
  String get appointmentsLast90DaysHeader => 'Appointments · last 90 days';

  @override
  String get couldNotLoadAppointmentStats =>
      'Could not load appointment stats.';

  @override
  String get noShowRiskModelNote =>
      'No-show risk predictions come from the offline logistic-regression model (RQ2).';

  @override
  String get operationalHealthHeader => 'Operational health (this session)';

  @override
  String get operationalHealthAllClear =>
      'No threshold breached in this session. Signals are kept in memory only and reset when the app reloads.';

  @override
  String get crashFreeSessionsLabel => 'Crash-free sessions';

  @override
  String get operationalEventsLabel => 'Events recorded';

  @override
  String operationalBreachTitle(String id, int observed) {
    return '$id: $observed in window';
  }

  @override
  String get copyOperationalEvidence => 'Copy evidence (JSON)';

  @override
  String get operationalEvidenceCopied =>
      'Operational evidence copied. It contains no patient data.';

  @override
  String get allAppointmentsTitle => 'Appointments';

  @override
  String get couldNotLoadAppointmentsAdmin => 'Could not load appointments.';

  @override
  String get noAppointmentsInView => 'No appointments in this view.';

  @override
  String get unassignedLabel => 'Unassigned';

  @override
  String get recomputeTooltip => 'Recompute';

  @override
  String get couldNotComputeForecast => 'Could not compute the forecast.';

  @override
  String get forecastExplainerNote =>
      'Busiest window per weekday from appointment history. Capacity flags compare demand with active staff schedule templates; they are not predictions.';

  @override
  String get demandLevelHigh => 'High demand';

  @override
  String get demandLevelModerate => 'Moderate';

  @override
  String get demandLevelLow => 'Light';

  @override
  String get overflowRiskLabel => 'Above scheduled capacity';

  @override
  String get noHistoryYet => 'No history yet';

  @override
  String peakWindowSummary(String window, int count) {
    return 'Peak $window · up to $count/hr';
  }

  @override
  String get billingTitle => 'Billing';

  @override
  String get couldNotLoadInvoicesAdmin => 'Could not load invoices.';

  @override
  String get noInvoicesInView => 'No invoices in this view.';

  @override
  String get markPaidAction => 'Mark paid';

  @override
  String get cancelThisInvoiceTitle => 'Cancel this invoice?';

  @override
  String get patientWillNoLongerOweIt => 'The patient will no longer owe it.';

  @override
  String get cancelInvoiceAction => 'Cancel invoice';

  @override
  String invoiceMarkedStatus(String status) {
    return 'Invoice marked $status.';
  }

  @override
  String get newDepartmentAction => 'New department';

  @override
  String get noDepartmentsYet => 'No departments yet.';

  @override
  String get editAction => 'Edit';

  @override
  String get deleteAction => 'Delete';

  @override
  String deleteConfirmTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String get cannotBeUndoneNote => 'This cannot be undone.';

  @override
  String itemDeletedSnackbar(String name) {
    return '$name deleted';
  }

  @override
  String get editDepartmentTitle => 'Edit department';

  @override
  String get descriptionOptionalLabel => 'Description (optional)';

  @override
  String get couldNotLoadSettings => 'Could not load settings.';

  @override
  String get aiFeaturesEnabledTitle => 'AI features enabled';

  @override
  String get aiFeaturesEnabledSubtitle =>
      'Turn off to hide all AI surfaces entirely.';

  @override
  String get forceMockModeTitle => 'Force mock mode';

  @override
  String get forceMockModeSubtitle =>
      'Use the offline deterministic assistant even when a key is set. Recommended for demos.';

  @override
  String get llmProviderHeader => 'LLM provider (Google Gemini, free tier)';

  @override
  String get demoDataHeader => 'Demo data';

  @override
  String get reseedDemoDataTitle => 'Re-seed demo data';

  @override
  String get reseedDemoDataSubtitle =>
      'Wipe and regenerate the synthetic dataset.';

  @override
  String get reseedConfirmTitle => 'Re-seed?';

  @override
  String get reseedConfirmBody =>
      'This deletes all current data and regenerates the demo dataset.';

  @override
  String get reseedAction => 'Re-seed';

  @override
  String reseededSnackbar(int patients, int appointments) {
    return 'Re-seeded: $patients patients, $appointments appointments.';
  }

  @override
  String get modelFieldLabel => 'Model';

  @override
  String get modelFieldHelper => 'e.g. gemini-2.0-flash, gemini-2.5-flash';

  @override
  String get apiKeySetTitle => 'API key set';

  @override
  String get apiKeyStoredNote => 'Stored in the OS secure store.';

  @override
  String get replaceAction => 'Replace';

  @override
  String get apiKeyFieldLabel => 'API key';

  @override
  String get apiKeyHelper =>
      'aistudio.google.com/apikey — never logged or committed';

  @override
  String get noApiKeySet => 'No API key set.';

  @override
  String get connectionOkMessage => 'Connection OK — the model responded.';

  @override
  String connectionFailedMessage(String error) {
    return 'Failed: $error';
  }

  @override
  String get testConnectionAction => 'Test connection';

  @override
  String get systemHealthHeader => 'System health';

  @override
  String get analyticsAction => 'Analytics';

  @override
  String get recentActivityHeader => 'Recent activity';

  @override
  String get allClearTitle => 'All clear';

  @override
  String get settingSaveFailedMessage =>
      'Couldn\'t save that setting. It has been changed back.';

  @override
  String get smsChannelSubtitle => 'Appointment reminders by text message';

  @override
  String get emailChannelSubtitle => 'Reminders and receipts by email';

  @override
  String get pushChannelSubtitle =>
      'Browser alerts while myhealth is open. Reminders that fall due while it is closed appear in your inbox when you return.';

  @override
  String get inAppAlwaysOnNote =>
      'In-app notifications are always on, so a reminder always reaches your inbox. Text-message and email delivery are not available in this prototype.';

  @override
  String get resetNotificationsTitle => 'Reset notifications';

  @override
  String get resetNotificationsMessage =>
      'Turn email and push back on, SMS off, and sounds on?';

  @override
  String get resetAppearanceTitle => 'Reset appearance';

  @override
  String get resetAppearanceMessage =>
      'Return theme, text size, motion and contrast to their defaults?';

  @override
  String get resetAction => 'Reset';

  @override
  String get highContrastLabel => 'High contrast';

  @override
  String get highContrastSubtitle => 'Darker text and stronger borders';

  @override
  String get motionLabel => 'Motion';

  @override
  String get motionSystem => 'System';

  @override
  String get motionReduced => 'Reduced';

  @override
  String get motionFull => 'Full';

  @override
  String get pushLabel => 'Browser alerts';

  @override
  String showOlderVisitsAction(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show $count older visits',
      one: 'Show $count older visit',
    );
    return '$_temp0';
  }

  @override
  String get appointmentDetailTitle => 'Appointment details';

  @override
  String appointmentTimeZone(String zone) {
    return 'Local time ($zone)';
  }

  @override
  String get appointmentCheckInInstructions =>
      'Arrive 15 minutes early and bring your identification. Check in at the room shown above.';

  @override
  String get appointmentNotFoundNote => 'This appointment could not be found';

  @override
  String get addToCalendarAction => 'Add to calendar';

  @override
  String get contactSupportAction => 'Contact support';

  @override
  String get calendarFileSavedMessage => 'Calendar file saved';

  @override
  String get chooseATimeTitle => 'Choose a time';

  @override
  String get noOpenSlotsThatDay => 'No open slots that day';

  @override
  String get changePasswordTitle => 'Change password';

  @override
  String get changePasswordAction => 'Change password';

  @override
  String get currentPasswordLabel => 'Current password';

  @override
  String get passwordChangedSnackbar => 'Password changed.';

  @override
  String get passwordResetRequestedBadge => 'Password reset requested';

  @override
  String get passwordResetRequestedTitle => 'Request sent';

  @override
  String get passwordResetRequestedBody =>
      'If that matches an account, our team will verify your identity and help you regain access. This can take a little time — thank you for your patience.';

  @override
  String get riskFlagsCheckFailed =>
      'Couldn\'t check risk flags for this patient';

  @override
  String get queuesCheckFailedTitle => 'Couldn\'t check queues';

  @override
  String get queuesCheckFailedSubtitle =>
      'Some queues failed to load — tap to try again';

  @override
  String get queuesCheckingTitle => 'Checking queues…';

  @override
  String get queuesCheckingSubtitle =>
      'Loading invoices, reports, visit and referral requests';

  @override
  String get noQueuesWaitingSubtitle =>
      'No invoices, reports, visit or referral requests waiting';

  @override
  String unpaidInvoiceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unpaid invoices',
      one: '$count unpaid invoice',
    );
    return '$_temp0';
  }

  @override
  String openReportCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count open reports',
      one: '$count open report',
    );
    return '$_temp0';
  }

  @override
  String visitRequestCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count visit requests',
      one: '$count visit request',
    );
    return '$_temp0';
  }

  @override
  String referralRequestCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count referral requests',
      one: '$count referral request',
    );
    return '$_temp0';
  }

  @override
  String thingsNeedYouTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count things need you',
      one: '$count thing needs you',
    );
    return '$_temp0';
  }

  @override
  String get viewDetailedAnalytics => 'View detailed analytics';

  @override
  String get referralRequestsTitle => 'Referral requests';

  @override
  String get noReferralRequestsWaiting => 'No referral requests waiting.';

  @override
  String get aClinicianFallback => 'A clinician';

  @override
  String requestedByOn(String name, String date) {
    return 'Requested by $name · $date';
  }

  @override
  String get actionButton => 'Action';

  @override
  String get rejectAction => 'Reject';

  @override
  String patientReferredSnackbar(String name) {
    return '$name referred.';
  }

  @override
  String get rejectThisRequestTitle => 'Reject this request';

  @override
  String get whyNoReferralNeededHint => 'Why is no referral needed?';

  @override
  String get actionReferralTitle => 'Action referral';

  @override
  String get anotherDepartmentSegment => 'Another department';

  @override
  String get anotherHospitalSegment => 'Another hospital';

  @override
  String get hospitalLabel => 'Hospital';

  @override
  String get departmentLabel => 'Department';

  @override
  String get noteForRecordOptionalLabel => 'Note for the record (optional)';

  @override
  String get referPatientAction => 'Refer patient';

  @override
  String get addUserAction => 'Add user';

  @override
  String get broadcastAction => 'Broadcast';

  @override
  String get createInvoiceAction => 'Create invoice';

  @override
  String feedbackActionWithCount(int count) {
    return 'Feedback ($count)';
  }

  @override
  String get homeVisitsAction => 'Home visits';

  @override
  String homeVisitsActionWithCount(int count) {
    return 'Home visits ($count)';
  }

  @override
  String get referralsAction => 'Referrals';

  @override
  String referralsActionWithCount(int count) {
    return 'Referrals ($count)';
  }

  @override
  String get reseedDataAction => 'Re-seed data';

  @override
  String get addAPersonTitle => 'Add a…';

  @override
  String get reseedDemoDataConfirmTitle => 'Re-seed demo data?';

  @override
  String get reseedWipeWarningBody =>
      'This wipes every account, appointment and record and rebuilds the demo dataset. You will be signed out.';

  @override
  String get reseedingEllipsis => 'Re-seeding…';

  @override
  String reseededFullSnackbar(int patients, int staff, int appointments) {
    return 'Re-seeded: $patients patients, $staff staff, $appointments appointments.';
  }

  @override
  String sentToCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sent to $count people.',
      one: 'Sent to $count person.',
    );
    return '$_temp0';
  }

  @override
  String get broadcastNotificationTitle => 'Broadcast a notification';

  @override
  String get sendToLabel => 'Send to';

  @override
  String get allPatientsOption => 'All patients';

  @override
  String get allStaffOption => 'All staff';

  @override
  String get everyoneOption => 'Everyone';

  @override
  String get categoryLabel => 'Category';

  @override
  String get messageLabel => 'Message';

  @override
  String get createAnInvoiceTitle => 'Create an invoice';

  @override
  String get amountBdBeforeTaxLabel => 'Amount (BD, before tax)';

  @override
  String get whatIsThisForOptionalLabel => 'What is this for? (optional)';

  @override
  String taxTotalDueNote(String total, String date) {
    return '+ 10% tax = BD $total total · due $date';
  }

  @override
  String get raiseInvoiceAction => 'Raise invoice';

  @override
  String invoiceRaisedSnackbar(String amount) {
    return 'Invoice raised — BD $amount.';
  }

  @override
  String get userManagementTitle => 'User management';

  @override
  String get searchByNameOrEmailHint => 'Search by name or email';

  @override
  String get addPatientAction => 'Add patient';

  @override
  String get addStaffAction => 'Add staff';

  @override
  String get addAdminAction => 'Add admin';

  @override
  String get couldNotLoadUsers => 'Could not load users.';

  @override
  String get noUsersInGroup => 'No users in this group.';

  @override
  String noUsersMatchQuery(String query) {
    return 'No users match “$query”.';
  }

  @override
  String emailDeactivatedLabel(String email) {
    return '$email · deactivated';
  }

  @override
  String get deactivateAction => 'Deactivate';

  @override
  String get reactivateAction => 'Reactivate';

  @override
  String get resetPasswordAction => 'Reset password';

  @override
  String get bookAppointmentAction => 'Book appointment';

  @override
  String get referAction => 'Refer';

  @override
  String userDeactivatedSnackbar(String name) {
    return '$name deactivated';
  }

  @override
  String userReactivatedSnackbar(String name) {
    return '$name reactivated';
  }

  @override
  String passwordResetForSnackbar(String name) {
    return 'Password reset for $name';
  }

  @override
  String get nationalIdLabel => 'National ID';

  @override
  String get statusLabel => 'Status';

  @override
  String get accountActiveLabel => 'Active';

  @override
  String get accountDeactivatedLabel => 'Deactivated';

  @override
  String get joinedLabel => 'Joined';

  @override
  String get newTemporaryPasswordTitle => 'New temporary password';

  @override
  String get addAnAdministratorTitle => 'Add an administrator';

  @override
  String get addAPatientTitle => 'Add a patient';

  @override
  String get fullNameLabel => 'Full name';

  @override
  String get temporaryPasswordLabel => 'Temporary password (8+ chars)';

  @override
  String get createAction => 'Create';

  @override
  String createdSnackbar(String name) {
    return '$name created';
  }

  @override
  String get addStaffMemberTitle => 'Add staff member';

  @override
  String get doctorOption => 'Doctor';

  @override
  String get nurseOption => 'Nurse';

  @override
  String get receptionistOption => 'Receptionist';

  @override
  String get pharmacistOption => 'Pharmacist';

  @override
  String get dentistOption => 'Dentist';

  @override
  String get specialtyUnitOptionalLabel => 'Specialty / unit (optional)';

  @override
  String get specialtyOptionalLabel => 'Specialty (optional)';

  @override
  String get noneOption => 'None';

  @override
  String get bookAnAppointmentTitle => 'Book an appointment';

  @override
  String forPatientLabel(String name) {
    return 'For $name';
  }

  @override
  String get clinicDaysHelpText => 'Clinic days: Sunday–Thursday';

  @override
  String get clinicHoursHelpText => 'Clinic hours: 08:00–20:00';

  @override
  String get chooseDepartmentFirstHelper => 'Choose a department first';

  @override
  String get noDoctorsInDepartmentHelper => 'No doctors in this department';

  @override
  String get doctorLabel => 'Doctor';

  @override
  String get dateLabel => 'Date';

  @override
  String get timeLabel => 'Time';

  @override
  String get pickTimeBetweenNote => 'Pick a time between 08:00 and 20:00.';

  @override
  String get visitTypeFieldLabel => 'Visit type';

  @override
  String get reasonOptionalLabel => 'Reason (optional)';

  @override
  String appointmentBookedForSnackbar(String name) {
    return 'Appointment booked for $name';
  }

  @override
  String get reasonForReferralLabel => 'Reason for referral';

  @override
  String patientReferredToSnackbar(String name, String destination) {
    return '$name referred to $destination';
  }

  @override
  String get textSizeLabel => 'Text size';

  @override
  String textSizeCaption(String level) {
    return '$level — app text size; your device accessibility scaling still applies';
  }

  @override
  String get textScaleSmall => 'Small';

  @override
  String get textScaleDefault => 'Default';

  @override
  String get textScaleLarge => 'Large';

  @override
  String get notificationChannelsLabel => 'Notification channels';

  @override
  String get smsLabel => 'SMS';

  @override
  String get soundsLabel => 'Sounds';

  @override
  String get soundsSubtitle =>
      'A short cue when a message arrives, and when a working status changes';

  @override
  String get notificationChannelsCaption =>
      'Where appointment reminders and care alerts reach you.';

  @override
  String get personalInfoTitle => 'Personal info';

  @override
  String get personalInfoSubtitle => 'Name, contact, date of birth';

  @override
  String get healthDetailsTitle => 'Health details';

  @override
  String get healthDetailsSubtitle => 'Blood type, allergies, conditions';

  @override
  String get walletTitle => 'Wallet';

  @override
  String get walletSubtitle => 'Saved cards and payment history';

  @override
  String get familyNetworkTitle => 'Family network';

  @override
  String get familyNetworkSubtitle => 'People linked to your account';

  @override
  String get profileUpdatedSnackbar => 'Profile updated.';

  @override
  String get firstNameLabel => 'First name';

  @override
  String get lastNameLabel => 'Last name';

  @override
  String get cprLabel => 'CPR';

  @override
  String cprDigitsHelper(int count) {
    return '$count/9 digits';
  }

  @override
  String get dateOfBirthDdmmyyyyLabel => 'Date of birth (DD/MM/YYYY)';

  @override
  String get genderFieldLabel => 'Gender';

  @override
  String get healthDetailsUpdatedSnackbar => 'Health details updated.';

  @override
  String get bloodTypeLabel => 'Blood type';

  @override
  String get unknownOption => 'Unknown';

  @override
  String get separateWithCommasHelper => 'Separate with commas';

  @override
  String get chronicConditionsLabel => 'Chronic conditions';

  @override
  String get emergencyContactLabel => 'Emergency contact';

  @override
  String get emergencyContactHint => 'Name · phone';

  @override
  String get sharedWithCliniciansNote =>
      'Shared with the clinicians who treat you.';

  @override
  String get couldNotLoadYourAllergies => 'Could not load your allergies.';

  @override
  String get shownToCliniciansNote =>
      'Shown to every clinician who treats you and printed on your reports. Keep it accurate.';

  @override
  String get addYourAllergiesAction => 'Add your allergies';

  @override
  String get updateAllergiesAction => 'Update allergies';

  @override
  String get knownAllergiesLabel => 'Known allergies';

  @override
  String get noAllergiesRecordedTitle => 'No allergies recorded';

  @override
  String get noAllergiesRecordedSubtitle =>
      'If you have any drug, food or other allergies, add them so your care team can see them.';

  @override
  String get couldNotLoadFamilyMembers => 'Could not load family members.';

  @override
  String get noFamilyMembersLinkedYet => 'No family members linked yet.';

  @override
  String get addFamilyMemberAction => 'Add family member';

  @override
  String removeConfirmTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String get unlinksFromFamilyNetworkNote =>
      'This unlinks them from your family network.';

  @override
  String get editFamilyMemberTitle => 'Edit family member';

  @override
  String get relationshipLabel => 'Relationship';

  @override
  String get firstNameRequiredLabel => 'First name *';

  @override
  String get lastNameRequiredLabel => 'Last name *';

  @override
  String get cprOptionalLabel => 'CPR (optional)';

  @override
  String get dobDdmmyyyyOptionalLabel => 'Date of birth (DD/MM/YYYY, optional)';

  @override
  String get genderOptionalLabel => 'Gender (optional)';

  @override
  String get bloodTypeOptionalLabel => 'Blood type (optional)';

  @override
  String get saveChangesAction => 'Save changes';

  @override
  String cprValueLabel(String value) {
    return 'CPR $value';
  }

  @override
  String get familyRelationshipSpouse => 'Spouse';

  @override
  String get familyRelationshipChild => 'Child';

  @override
  String get familyRelationshipParent => 'Parent';

  @override
  String get familyRelationshipSibling => 'Sibling';

  @override
  String get familyRelationshipGuardian => 'Guardian';

  @override
  String get familyRelationshipOther => 'Other';

  @override
  String get linkedAccountsTitle => 'Linked accounts';

  @override
  String get linkAccountAction => 'Link account';

  @override
  String get linkAccountSheetTitle => 'Link an account';

  @override
  String get linkAccountSearchHint => 'Search by name, phone or national ID';

  @override
  String get linkAccountSearchHelper =>
      'They must already have a myhealth account.';

  @override
  String get noAccountsFound => 'No accounts found.';

  @override
  String get permissionQuestionLabel => 'What can they do?';

  @override
  String get viewOnlyPermissionLabel => 'Can view only';

  @override
  String get viewOnlyPermissionDescription =>
      'Sees your appointments and health records.';

  @override
  String get managePermissionLabel => 'Can manage';

  @override
  String get managePermissionDescription =>
      'Can also cancel and reschedule your appointments.';

  @override
  String get requestSentMessage => 'Request sent';

  @override
  String get acceptButton => 'Accept';

  @override
  String get pendingRequestsTitle => 'Pending requests';

  @override
  String requestsAccessNote(String name) {
    return '$name wants this access to your account:';
  }

  @override
  String get sentRequestsTitle => 'Sent requests';

  @override
  String waitingForAcceptanceNote(String name) {
    return 'Waiting for $name to accept.';
  }

  @override
  String get noLinkedAccountsYet => 'No linked accounts yet.';

  @override
  String get viewersOfMeTitle => 'Who can see you';

  @override
  String get noOneElseHasAccess => 'No one else has access to your account.';

  @override
  String unlinkAccountTitle(String name) {
    return 'Unlink $name?';
  }

  @override
  String get unlinkAccountNote => 'They will lose all access to your account.';

  @override
  String get unlinkAction => 'Unlink';

  @override
  String revokeAccessNote(String name) {
    return '$name will no longer be able to see your account.';
  }

  @override
  String get viewAccountAction => 'View';

  @override
  String get linkedAccountAppointmentsTitle => 'Appointments';

  @override
  String get linkedAccountHealthTitle => 'Health records';

  @override
  String get viewOnlyAccessNote =>
      'You have view-only access — you can\'t book, cancel or reschedule.';

  @override
  String get noAccessToThisAccount => 'You do not have access to this account.';

  @override
  String get couldNotSendRequest => 'Could not send the request.';

  @override
  String get visitedDoctorsTitle => 'Visited doctors';

  @override
  String get couldNotLoadYourCareTeam => 'Could not load your care team.';

  @override
  String get noPastVisitsYetMessage =>
      'No past visits yet.\nDoctors you see will appear here.';

  @override
  String visitCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count visits',
      one: '$count visit',
    );
    return '$_temp0';
  }

  @override
  String lastVisitLabel(String date) {
    return 'Last $date';
  }

  @override
  String nextVisitLabel(String date) {
    return 'Next $date';
  }

  @override
  String get generalDepartmentFallback => 'General';

  @override
  String get bookAgainAction => 'Book again';

  @override
  String get navHome => 'Home';

  @override
  String get navNutrition => 'Nutrition';

  @override
  String get navAppointments => 'Appointment';

  @override
  String get navRecords => 'Records';

  @override
  String get navDashboard => 'Dashboard';

  @override
  String get navPatients => 'Patients';

  @override
  String get navTasks => 'Tasks';

  @override
  String get navSchedule => 'Schedule';

  @override
  String get navUsers => 'Users';

  @override
  String get navDepartments => 'Departments';

  @override
  String get navBilling => 'Billing';

  @override
  String get pickPatientPlaceholder => 'Pick a patient to open their chart.';

  @override
  String idValueLabel(String value) {
    return 'ID $value';
  }

  @override
  String get recoveryCodeSentTitle => 'Check your email';

  @override
  String get recoveryCodeSentBody =>
      'If that matches an account, we sent a 6-digit code to the email on file. It works once and expires in 10 minutes.';

  @override
  String get recoveryCodeLabel => '6-digit code';

  @override
  String get recoveryCodeRequired => 'Enter the 6-digit code from your email.';

  @override
  String get recoveryConfirmPasswordLabel => 'Confirm new password';

  @override
  String get recoveryResetButton => 'Set new password';

  @override
  String get recoveryResendButton => 'Send a new code';

  @override
  String get recoveryDoneTitle => 'Password updated';

  @override
  String get recoveryDoneBody =>
      'Your password was changed and any other codes were cancelled. Sign in with your new password.';

  @override
  String get recoveryDemoInboxTitle => 'Demo inbox — simulated email';

  @override
  String get recoveryDemoInboxBody =>
      'This demo has no email service. A code that would be emailed to the account appears here instead.';

  @override
  String recoveryDemoCodeFor(String sentTo, String code) {
    return 'To $sentTo: $code';
  }

  @override
  String get sessionResumeHint =>
      'Sign in with the same account to pick up where you left off.';

  @override
  String get sessionWarningTitle => 'Still there?';

  @override
  String sessionWarningBody(String time) {
    return 'For your privacy you’ll be signed out in $time.';
  }

  @override
  String get staySignedIn => 'Stay signed in';

  @override
  String get reauthTitle => 'Confirm it’s you';

  @override
  String get reauthBody => 'Enter your password to continue with this change.';

  @override
  String get accessDeniedTitle => 'You don’t have access to this';

  @override
  String get accessDeniedBody =>
      'This belongs to another account, or your access to it has ended.';

  @override
  String get loadMore => 'Load more';

  @override
  String updatedAgo(String time) {
    return 'Updated $time';
  }

  @override
  String get draftSaving => 'Saving draft…';

  @override
  String draftSavedAt(String time) {
    return 'Draft saved $time';
  }

  @override
  String get draftSaveFailed =>
      'Draft not saved. Your text is still on this screen.';

  @override
  String get draftConflict => 'This draft was changed on another screen.';

  @override
  String get retrySaveAction => 'Retry save';

  @override
  String get loadSavedDraftAction => 'Load saved draft';

  @override
  String get draftRestoreFailed =>
      'Couldn\'t load the saved draft. Anything you type is saved as a new draft.';

  @override
  String get signingRequiresDoctor =>
      'A doctor signs and completes this visit. Your draft is saved for them.';

  @override
  String get abnormalFlagUnknown => 'No range';

  @override
  String get labValueUnknownRangeHint =>
      'No reference range was supplied, so this value has not been judged normal or abnormal.';

  @override
  String get messageResponseExpectation =>
      'Your care team replies within one working day. Not for emergencies: call 999 or go to the nearest emergency department.';

  @override
  String get resultsToReviewHeader => 'Results to review';

  @override
  String get noResultsToReview => 'No results waiting for you.';

  @override
  String get couldNotLoadResultReviews => 'Couldn\'t load results to review.';

  @override
  String resultReviewDue(String time) {
    return 'Due $time';
  }

  @override
  String resultReviewOverdue(String time) {
    return 'Overdue since $time';
  }

  @override
  String get resultReviewHeader => 'Clinical review';

  @override
  String get resultReviewStatusUnassigned => 'Unassigned';

  @override
  String get resultReviewStatusAssigned => 'Assigned';

  @override
  String get resultReviewStatusInReview => 'In review';

  @override
  String get resultReviewStatusResolved => 'Reviewed';

  @override
  String get resultReviewStatusEscalated => 'Escalated';

  @override
  String get workPriorityRoutine => 'Routine';

  @override
  String get workPriorityPriority => 'Priority';

  @override
  String get workPriorityUrgent => 'Urgent';

  @override
  String resultReviewOwner(String name) {
    return 'Owner: $name';
  }

  @override
  String resultReviewCoveredBy(String name) {
    return 'Covered by: $name';
  }

  @override
  String get startReviewAction => 'Start review';

  @override
  String get resolveReviewAction => 'Mark reviewed';

  @override
  String get escalateReviewAction => 'Escalate';

  @override
  String get reviewOutcomeLabel => 'Outcome (what was decided)';

  @override
  String get escalateToLabel => 'Escalate to';

  @override
  String get escalationReasonLabel => 'Why it needs escalating';

  @override
  String get resultReviewUpdated => 'Result review updated.';

  @override
  String labVerifiedBy(String name) {
    return 'Verified by $name';
  }

  @override
  String get labUnverified => 'Not yet verified';

  @override
  String labSourceLabel(String source) {
    return 'Source: $source';
  }

  @override
  String get referralRequestStatusClarification => 'Needs clarification';

  @override
  String get referralRequestStatusAccepted => 'Accepted';

  @override
  String get referralRequestStatusArranged => 'Arranged in clinic';

  @override
  String get referralRequestStatusClosed => 'Closed';

  @override
  String get invoiceStatusRefunded => 'Refunded';

  @override
  String get paymentPendingTitle => 'Confirming your payment';

  @override
  String get checkPaymentStatusAction => 'Check payment status';

  @override
  String get paymentStillConfirming =>
      'Still waiting for the payment provider. You have not been charged twice, and the bill stays unpaid until it is confirmed.';

  @override
  String get paymentReleasedMessage =>
      'The payment did not go through and nothing was charged. You can try again.';

  @override
  String get paymentConfirmingChip => 'Confirming payment…';

  @override
  String get paymentHistoryHeader => 'Payment history';

  @override
  String get couldNotLoadPayments => 'Couldn\'t load payment history.';

  @override
  String get recordDeskPaymentAction => 'Record desk payment';

  @override
  String get receiptNumberLabel => 'Receipt number';

  @override
  String get paymentNoteOptionalLabel => 'Note (optional)';

  @override
  String get deskPaymentRecorded => 'Payment recorded.';

  @override
  String get refundAction => 'Refund';

  @override
  String get refundAmountLabel => 'Amount to refund (BD)';

  @override
  String get refundReasonLabel => 'Reason for refund';

  @override
  String get refundRecorded => 'Refund completed.';

  @override
  String get reconcilePaymentsAction => 'Reconcile payments';

  @override
  String reconciledCount(int count) {
    return '$count unconfirmed payment(s) resolved.';
  }

  @override
  String get paymentKindCharge => 'Payment';

  @override
  String get paymentKindTopUp => 'Wallet top-up';

  @override
  String get paymentKindRefund => 'Refund';

  @override
  String get paymentStatusInitiated => 'Confirming';

  @override
  String get paymentStatusAuthorized => 'Authorised';

  @override
  String get paymentStatusSettled => 'Completed';

  @override
  String get paymentStatusFailed => 'Failed — not charged';

  @override
  String get paymentStatusVoided => 'Voided';

  @override
  String paymentReferenceLabel(String reference) {
    return 'Ref $reference';
  }

  @override
  String get topUpPendingMessage =>
      'We could not confirm this top-up yet. Your balance only changes once the provider confirms it, and you will not be charged twice.';

  @override
  String get channelNotAvailableInPrototype =>
      'Not available in this prototype';

  @override
  String get alertsAllowed => 'Browser alerts are allowed.';

  @override
  String get alertsNotRequested =>
      'This browser has not been asked to show alerts yet.';

  @override
  String get allowAlertsAction => 'Allow browser alerts';

  @override
  String get alertsBlocked =>
      'Alerts are blocked in your browser settings. Reminders still arrive in your inbox.';

  @override
  String get alertsUnsupported =>
      'This device cannot show alerts. Reminders arrive in your inbox.';

  @override
  String get importForLabel => 'This document is for';

  @override
  String get importForMe => 'Me';

  @override
  String get importIssuerLabel => 'Issued by';

  @override
  String get importIssuerHelper =>
      'The lab, hospital or clinic that produced it';

  @override
  String get importIssuerRequired => 'Say who issued this document.';

  @override
  String get importReviewNotice =>
      'Imported documents are marked \"not reviewed by a clinician\" until your care team reviews them. The original file is kept with the record.';

  @override
  String get provenanceHeader => 'Where this came from';

  @override
  String provenanceIssuer(String issuer) {
    return 'Issued by: $issuer';
  }

  @override
  String provenanceImportedOn(String date) {
    return 'Imported $date';
  }

  @override
  String provenanceFile(String name, String size) {
    return 'Original file: $name ($size)';
  }

  @override
  String get importStatusPending => 'Not yet reviewed by a clinician';

  @override
  String get importStatusReviewed => 'Reviewed by a clinician';

  @override
  String get importStatusRejected =>
      'Reviewed — not accepted into your clinical record';

  @override
  String get openOriginalAction => 'Open original file';

  @override
  String get exportRecordAction => 'Export as PDF';

  @override
  String get acceptImportAction => 'Accept import';

  @override
  String get rejectImportAction => 'Reject';

  @override
  String get rejectImportReasonLabel => 'Why it is not accepted';

  @override
  String get importReviewSaved => 'Import review saved.';

  @override
  String get feedbackSessionExpired =>
      'Your session has ended. Sign in again to continue.';

  @override
  String get feedbackReauthRequired => 'Confirm your password to continue.';

  @override
  String get feedbackConflict =>
      'Someone changed this first. Reload to see the latest before trying again.';

  @override
  String get feedbackOffline =>
      'Couldn\'t reach myhealth. Check your connection and try again.';

  @override
  String get feedbackUnexpected =>
      'Something went wrong. Nothing was changed; please try again.';

  @override
  String get reloadAction => 'Reload';

  @override
  String get signInAgainAction => 'Sign in again';

  @override
  String staleDataBanner(String time) {
    return 'Last updated $time. This may be out of date.';
  }

  @override
  String get refreshFailedShowingPrevious =>
      'Couldn\'t refresh. Showing what loaded before.';

  @override
  String get needsAttentionHeader => 'Needs attention';

  @override
  String get attentionResultReviews => 'Results needing a clinician';

  @override
  String get attentionMessages => 'Patient messages past their reply time';

  @override
  String get attentionReferrals => 'Open referrals';

  @override
  String get attentionPayments => 'Payments to confirm or refund';

  @override
  String get attentionDeliveries => 'Notifications not delivered';

  @override
  String get attentionOverdueInvoices => 'Overdue invoices';

  @override
  String get attentionPasswordResets => 'Password reset requests';

  @override
  String get attentionHomeVisits => 'Home-visit requests';

  @override
  String get attentionFeedback => 'Open feedback reports';

  @override
  String attentionPartUnassigned(int n) {
    return '$n unassigned';
  }

  @override
  String attentionPartOverdue(int n) {
    return '$n overdue';
  }

  @override
  String attentionPartEscalated(int n) {
    return '$n escalated';
  }

  @override
  String attentionPartUnowned(int n) {
    return '$n without an owner';
  }

  @override
  String attentionPartUnconfirmed(int n) {
    return '$n unconfirmed';
  }

  @override
  String attentionPartNeedsRefund(int n) {
    return '$n to refund';
  }

  @override
  String attentionPartFailed(int n) {
    return '$n failed';
  }

  @override
  String attentionPartLate(int n) {
    return '$n late';
  }

  @override
  String attentionOldest(String date) {
    return 'Waiting since $date';
  }

  @override
  String couldNotCheckQueue(String queue) {
    return 'Couldn\'t check: $queue';
  }

  @override
  String checkedAndClear(String queues) {
    return 'Checked and clear: $queues';
  }

  @override
  String get workQueueTitle => 'Work needing attention';

  @override
  String get assignAction => 'Assign';

  @override
  String get assignToLabel => 'Assign to';

  @override
  String get assignedByAdminNote => 'Assigned by the clinic administrator.';

  @override
  String get retryFailedDeliveriesAction => 'Retry failed deliveries';

  @override
  String deliveriesRequeued(int n) {
    return '$n deliveries queued again.';
  }

  @override
  String get nothingNeedsAttention => 'Nothing here needs attention.';

  @override
  String messageReplyWasDue(String time) {
    return 'Reply was due $time';
  }

  @override
  String clinicianLabel(String name) {
    return 'Clinician: $name';
  }

  @override
  String deliveryHealthSummary(int failed, int late) {
    return '$failed failed after retries · $late reminders more than an hour late';
  }

  @override
  String get awaitingReplyHeader => 'Awaiting your reply';

  @override
  String get noMessagesAwaiting => 'No patient messages are waiting for you.';

  @override
  String get couldNotLoadAwaiting => 'Couldn\'t load messages awaiting reply.';

  @override
  String coveringFor(String name) {
    return 'Covering for $name';
  }

  @override
  String replyBy(String time) {
    return 'Reply by $time';
  }

  @override
  String get needsYourAttentionHeader => 'Needs your attention';

  @override
  String homeUnreadReplies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new replies from your care team',
      one: '1 new reply from your care team',
    );
    return '$_temp0';
  }

  @override
  String homeOverdueBill(String amount) {
    return '$amount is past its due date';
  }

  @override
  String homePaymentsConfirming(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments are still being confirmed',
      one: '1 payment is still being confirmed',
    );
    return '$_temp0';
  }

  @override
  String get homeFamilyRequestsLabel => 'Family requests';

  @override
  String homeFamilyRequests(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people asked to link to your record',
      one: '1 person asked to link to your record',
    );
    return '$_temp0';
  }

  @override
  String get settingsDeviceScope => 'On this device';

  @override
  String get settingsDeviceScopeCaption =>
      'Saved in this browser and used by anyone who signs in here.';

  @override
  String get settingsAccountScope => 'For your account';

  @override
  String get settingsAccountScopeCaption =>
      'Saved for you on this device. Someone else signing in here keeps their own choices.';

  @override
  String get recordsBackToOverview => 'Back to Records';

  @override
  String get appointmentRecordsTitle => 'Records from this appointment';

  @override
  String get appointmentRecordsEmpty =>
      'No records have been linked to this appointment yet.';

  @override
  String get appointmentClinicVisit => 'Clinic visit';

  @override
  String get appointmentLaboratoryPanel => 'Laboratory panel';

  @override
  String get visitSummaryAction => 'Visit summary (PDF)';

  @override
  String get recommendedHint =>
      'Suggested from past visits. You can choose any time.';

  @override
  String get slotReasonReliable => 'Usually well attended';

  @override
  String slotReasonShortWait(int minutes) {
    return 'Short wait (about $minutes min)';
  }

  @override
  String get slotReasonYourTime => 'Near your usual visit time';

  @override
  String get slotReasonPopular => 'A popular time at the clinic';

  @override
  String get slotReasonEarliest => 'Earliest available time';

  @override
  String get referralUrgencyLabel => 'Urgency';

  @override
  String get referralUrgencyRoutine => 'Routine';

  @override
  String get referralUrgencyUrgent => 'Urgent';

  @override
  String get referralUrgencyEmergency => 'Emergency';

  @override
  String get verifyDocumentTitle => 'Verify document';

  @override
  String get verifyDocumentHint =>
      'Enter the verification code printed on the certificate or referral letter.';

  @override
  String get verifyCodeLabel => 'Verification code';

  @override
  String get verifyAction => 'Verify';

  @override
  String get verifyGenuine => 'Genuine document';

  @override
  String get verifyGenuineBody =>
      'Compare the paper with the details below. If anything differs, the paper is not the current version.';

  @override
  String get verifyNotFound =>
      'No document has this code. It may be mistyped or not genuine.';

  @override
  String get verifyPatient => 'Patient';

  @override
  String get verifyIssuedBy => 'Issued by';

  @override
  String get verifyIssuedOn => 'Issued on';

  @override
  String get verifyDocumentType => 'Document';

  @override
  String get verifyTypeCertificate => 'Medical certificate';

  @override
  String get verifyTypeReferral => 'Referral letter';

  @override
  String get visitSickLeaveHeading => 'Sick leave';

  @override
  String get visitInvoicesHeading => 'Bills';

  @override
  String get mealTargetsHeading => 'Per meal';

  @override
  String get uploadPdfForAiTooltip => 'Attach a document (PDF, Word or text)';

  @override
  String get documentReadyTitle => 'Your document is ready';

  @override
  String get openPdfAction => 'Open PDF';

  @override
  String get downloadPdfAction => 'Download';

  @override
  String get sharePdfAction => 'Share or save';

  @override
  String get pdfPreviewUnavailable =>
      'The preview can\'t be shown on this device. You can still share or save the PDF.';

  @override
  String medHowToTake(String instructions) {
    return 'How to take: $instructions';
  }

  @override
  String get medNoInstructions => 'Tap for details';

  @override
  String get medStatusCurrent => 'Currently taking';

  @override
  String get medStatusFinished => 'Finished';

  @override
  String get medDoseLabel => 'Dose';

  @override
  String get medHowOftenLabel => 'How often';

  @override
  String get medPeriodLabel => 'Period';

  @override
  String get medPrescribedByLabel => 'Prescribed by';

  @override
  String get medAskDoctor => 'Ask your doctor';

  @override
  String get medSafetyNote =>
      'Take it exactly as prescribed. Don\'t stop or change the dose without talking to your doctor.';

  @override
  String get requestRefillAction => 'Request a refill';

  @override
  String refillRequestMessage(String medication) {
    return 'Refill request: $medication. My supply has run out or is running low — please renew my prescription.';
  }

  @override
  String refillRequestSent(String doctor) {
    return 'Refill request sent to $doctor. Their reply will appear in your doctor chats.';
  }

  @override
  String get refillRequestFailed =>
      'Couldn\'t send the refill request. Please try again.';

  @override
  String get refillNoDoctor =>
      'No doctor to send this to yet. Please ask at your next visit.';

  @override
  String get scanQrTitle => 'Scan QR code';

  @override
  String get scanQrHint => 'Point the camera at the QR code on the document.';

  @override
  String get cameraUnavailable =>
      'The camera isn\'t available. Allow camera access, or type the code instead.';

  @override
  String get verifyFromPictureAction => 'Verify from a picture of the QR';

  @override
  String get noQrInPicture =>
      'No QR code found in that picture. Try a clearer screenshot or photo.';

  @override
  String partialOperationProgress(int completed, int total) {
    return 'Saved $completed of $total updates before stopping.';
  }

  @override
  String get recordsUploadDocument => 'Upload document';

  @override
  String get recordsAll => 'All records';

  @override
  String get recordsResults => 'Results';

  @override
  String get recordsDocuments => 'Documents';

  @override
  String get recordsUploads => 'Uploads';

  @override
  String get couldNotLoadAllergies => 'Could not load allergy information.';

  @override
  String get recordsFamilyUnavailable => 'Family access unavailable. Retry';

  @override
  String get recordsSubjectUnavailable =>
      'Patient information unavailable. Retry before continuing.';

  @override
  String get recordsPrescriptionVisit => 'Open prescription visit';

  @override
  String get recordsFilters => 'Filters';

  @override
  String get recordsDateRange => 'Date range';

  @override
  String get recordsClearDates => 'Clear dates';

  @override
  String get recordsFacility => 'Facility';

  @override
  String get recordsAuthor => 'Author';

  @override
  String get recordsAny => 'Any';

  @override
  String get recordsUnknownAuthor => 'Author unavailable';

  @override
  String get recordsReviewState => 'Review state';

  @override
  String get recordsReviewNotRequired => 'Review not required';

  @override
  String get recordsUnreadOnly => 'Unread only';

  @override
  String get recordsClearFilters => 'Clear filters';

  @override
  String get recordsApplyFilters => 'Done';

  @override
  String get recordsRead => 'Read';

  @override
  String get recordsUnread => 'Unread';

  @override
  String get recordsMarkRead => 'Mark as read';

  @override
  String get recordsMarkUnread => 'Mark as unread';

  @override
  String get recordsReadStateUnavailable => 'Read state unavailable. Retry';

  @override
  String get recordsDuplicate =>
      'This original file is already uploaded for this patient. Keep another copy only if intended.';

  @override
  String get recordsKeepDuplicate =>
      'I intend to upload another copy for this patient';

  @override
  String get recordsRequestCorrection => 'Request a correction';

  @override
  String get recordsCorrectionNotice =>
      'Describe what needs correction. This request does not edit the original record or signed note.';

  @override
  String get recordsCorrectionReason => 'What needs correction?';

  @override
  String get recordsCorrectionRequired => 'Describe the correction you need.';

  @override
  String get recordsSubmitCorrection => 'Submit request';

  @override
  String get recordsCorrectionSaved => 'Correction request saved for review.';

  @override
  String get recordsCorrectionPending =>
      'Correction requested · Pending review';

  @override
  String get recordsCorrectionsUnavailable =>
      'Correction requests unavailable. Retry';

  @override
  String get recordsOriginals => 'Original documents';

  @override
  String get recordsNoOriginal => 'No original file is stored for this record.';

  @override
  String get recordsRecordedInformation => 'Recorded information';

  @override
  String get recordsClinicalReview => 'Clinician review';

  @override
  String get recordsGeneratedSummary => 'Generated summary';

  @override
  String get recordsGeneratedNotice =>
      'The downloadable summary is generated from recorded information. It is separate from the original document and clinician review.';

  @override
  String get recordsPreviousResult => 'Previous matching result';

  @override
  String get recordsNoComparableResult =>
      'No earlier result with the same test and recorded unit.';

  @override
  String get recordsTrendsUnavailable => 'Previous results unavailable. Retry';

  @override
  String get documentValidityLegacy =>
      'Legacy registry entry — no immutable issued version';

  @override
  String get documentValidityValid => 'Valid issued version';

  @override
  String get documentValidityRevoked => 'Revoked document';

  @override
  String get documentValiditySuperseded => 'Replaced by a newer version';

  @override
  String get documentPoliciesTitle => 'Document policies';

  @override
  String get policyReviewIntro =>
      'Review the proposed sick-leave rules and wording for each language and audience. Approval records your clinic\'s acceptance of this version. It does not issue a document.';

  @override
  String get policyEnableExplanation =>
      'Enable clinic-wide policy management for this administrator to edit and approve templates. This does not grant clinical signing authority.';

  @override
  String get policyEnableManagement => 'Enable policy management';

  @override
  String get policyManagementEnabled =>
      'Policy management enabled for this administrator';

  @override
  String get policyGrantReason =>
      'Administrator explicitly enabled document policy management from the review screen.';

  @override
  String get policyDraft => 'Draft — not approved';

  @override
  String get policyApproved => 'Approved';

  @override
  String get policyRetired => 'Replaced policy version';

  @override
  String get policyClinicCopy => 'Clinic copy';

  @override
  String get policyEmployerCopy => 'Employer copy';

  @override
  String get policySchoolCopy => 'School copy';

  @override
  String get policySigningRule =>
      'Signing requires a separate signing grant, a verified current medical licence, a clinician profile and a care relationship. Nurses and unqualified administrators cannot sign.';

  @override
  String get policyClinicDisclosure =>
      'The clinic copy may include the clinical reason within clinical access rules.';

  @override
  String get policyExternalDisclosure =>
      'Employer and school copies include identity, attendance/leave dates, clinic, signer and verification. They omit diagnosis, medicines, allergies and unrelated clinical history.';

  @override
  String get policyWording => 'Document wording';

  @override
  String get policyAcceptance =>
      'I am authorized to approve these signing, disclosure and wording rules for the clinic. I have reviewed this saved version.';

  @override
  String get policySaveDraft => 'Save draft';

  @override
  String get policyDraftSaved => 'Draft saved — approval still required';

  @override
  String get policyApproveVersion => 'Approve this version';

  @override
  String get policyCreateVersion => 'Create a new draft version';

  @override
  String get policyWordingHint =>
      'Keep the fields in braces. The app fills them when a document is issued; diagnosis is only allowed in the clinic copy.';

  @override
  String get policyNoPolicies => 'No document policies available.';

  @override
  String get paAllDepartments => 'All';

  @override
  String get paAssistanceBody =>
      'We can show you what each clinic department treats, so you can choose where to book. This is general guidance, not a diagnosis.';

  @override
  String get paBillingPayments => 'Billing & Payments';

  @override
  String get paBloodDonation => 'Blood Donation';

  @override
  String get paBmiLabel => 'Body mass index (BMI)';

  @override
  String get paBmiNormal => 'Healthy range';

  @override
  String get paBmiObese => 'Obesity range';

  @override
  String get paBmiOver => 'Overweight range';

  @override
  String get paBmiUnder => 'Underweight range';

  @override
  String get paBookAppointment => 'Book Appointment';

  @override
  String get paBookAppointmentDesc =>
      'Choose a clinic or doctor, then pick a time that suits you.';

  @override
  String get paBsaLabel => 'Body surface area (Mosteller)';

  @override
  String get paCalculate => 'Calculate';

  @override
  String get paChooseClinicInstead => 'Choose a clinic instead';

  @override
  String get paClinic => 'Clinic';

  @override
  String get paClinicExplainer =>
      'These are the specialty departments of the myhealth clinic.';

  @override
  String get paClose => 'Close';

  @override
  String get paCompleteCheckup => 'Complete Checkup';

  @override
  String get paConvGlucose => 'Blood glucose';

  @override
  String get paConvHeight => 'Height';

  @override
  String get paConvTemperature => 'Temperature';

  @override
  String get paConvWeight => 'Weight';

  @override
  String get paDocuments => 'Documents';

  @override
  String get paEReferral => 'E-Referral';

  @override
  String get paEmergencyBody =>
      'If you or someone else may be in danger, call 999 (Bahrain emergency) or your local emergency number now or go to the nearest emergency department.';

  @override
  String get paEmergencyNotDispatch =>
      'myhealth cannot contact emergency services for you, and booking an appointment is not suitable for emergencies.';

  @override
  String get paEmergencyServices => 'Emergency';

  @override
  String get paEmergencyServicesDesc => 'What to do in an emergency.';

  @override
  String get paEmergencyTitle => 'In an emergency';

  @override
  String get paExplainReport => 'Explain a Report';

  @override
  String get paExplainReportDesc =>
      'Attach a document issued by MyHealth and get a simple explanation of what it says.';

  @override
  String get paFamilyLinked => 'Family & Linked Accounts';

  @override
  String get paFindDoctor => 'Find a Doctor';

  @override
  String get paFindDoctorDesc => 'Search clinicians by name or specialty.';

  @override
  String get paGeneralBooking => 'General';

  @override
  String get paGroupCare => 'Care & communication';

  @override
  String get paGroupRecords => 'Records & documents';

  @override
  String get paHealthCalculators => 'Calculators';

  @override
  String get paHealthCalculatorsDesc => 'BMI and body surface area.';

  @override
  String get paHealthConverters => 'Converters';

  @override
  String get paHealthConvertersDesc =>
      'Weight, height, temperature and glucose units.';

  @override
  String get paHealthRecords => 'Health Records';

  @override
  String get paHealthSummary => 'Health Summary';

  @override
  String get paHealthTools => 'Health Tools';

  @override
  String get paHeightCm => 'Height (cm)';

  @override
  String get paHeroReportBody =>
      'Attach a PDF, Word or text document. Care Navigator reads it on your device and summarizes what it says.';

  @override
  String get paHeroReportCta => 'Explain a report';

  @override
  String get paHeroReportTitle => 'Your reports, made clearer';

  @override
  String get paInClinicVisits => 'In-clinic visits';

  @override
  String get paIndoorNavigation => 'Indoor Navigation';

  @override
  String paInvalidRange(String min, String max) {
    return 'Enter a number from $min to $max.';
  }

  @override
  String get paLoadFailed => 'Couldn\'t load this list.';

  @override
  String get paMedications => 'Medications';

  @override
  String get paMessageCareTeam => 'Message your care team';

  @override
  String get paMyHealthServices => 'myhealth services';

  @override
  String get paMyProfile => 'My Profile';

  @override
  String get paNeedHelpBody => 'We\'ll help you find the right department.';

  @override
  String get paNeedHelpTitle => 'Need help choosing a clinic?';

  @override
  String get paHowToBookVideoTitle => 'How to book an appointment';

  @override
  String get paHowToBookVideoBody =>
      'Watch a short video that shows how to book a visit in MyHealth.';

  @override
  String get paVideoPlay => 'Play video';

  @override
  String get paVideoPause => 'Pause video';

  @override
  String get paVideoStop => 'Stop video';

  @override
  String get paVideoFullScreen => 'Open full screen';

  @override
  String get paVideoExitFullScreen => 'Close full screen';

  @override
  String get paVideoUnavailable =>
      'The video could not be played on this device.';

  @override
  String get paNews => 'News';

  @override
  String get paNoResults => 'No matches found.';

  @override
  String get paNoThanks => 'No, Thanks';

  @override
  String get paNotAvailableBadge => 'Not available';

  @override
  String get paNotifications => 'Notifications';

  @override
  String get paOpenAction => 'Open';

  @override
  String get paPersonalInformation => 'Personal Information';

  @override
  String get paPolicies => 'Policies';

  @override
  String get paPreferences => 'Preferences';

  @override
  String get paPrivacy => 'Privacy Policy';

  @override
  String get paQuickAccess => 'Quick Access';

  @override
  String get paQuickAccessSubtitle => 'Everything in your myhealth account.';

  @override
  String get paEditShortcutsHint =>
      'Use + on Services or Quick Access to add a shortcut.';

  @override
  String get paShortcutsEmpty => 'Tap Edit to add shortcuts.';

  @override
  String get paRegion => 'Region';

  @override
  String get paRegionUnavailableBody =>
      'myhealth currently has one clinic, so there are no regions to choose from. Pick a department or a doctor instead.';

  @override
  String get paRegionUnavailableTitle => 'No regions configured';

  @override
  String get paSearchClinics => 'Search departments';

  @override
  String get paSearchDoctors => 'Search by name or specialty';

  @override
  String get paSeeAvailability => 'See available times';

  @override
  String get paServiceUnavailableBody =>
      'This service is not available in this version of myhealth.';

  @override
  String get paServices => 'Services';

  @override
  String get paSickLeave => 'Sick Leave';

  @override
  String get paSpecialtyEmergencyNote =>
      'Severe or sudden symptoms? This is an emergency — tap here.';

  @override
  String get paSpecialtyGuideIntro =>
      'Each department below lists what it treats. Choose one to see its doctors.';

  @override
  String get paSpecialtyGuideTitle => 'Choosing a clinic';

  @override
  String get paTapToSelect => 'Tap to select';

  @override
  String get paTerms => 'Terms and Conditions';

  @override
  String get paToolsDisclaimer =>
      'For general information only. These results are not a diagnosis; ask your doctor about your health.';

  @override
  String get paVc1Body =>
      'Send questions to your clinicians and read their replies in Messages.';

  @override
  String get paVc1Title => 'Message your doctors';

  @override
  String get paVc2Body =>
      'Request a home visit when travelling to the clinic is difficult.';

  @override
  String get paVc2Title => 'Home visits';

  @override
  String get paVc3Body => 'View and download documents your care team issues.';

  @override
  String get paVc3Title => 'Documents online';

  @override
  String get paVc4Body => 'Live video consultations are not available yet.';

  @override
  String get paVc4Title => 'Video visits';

  @override
  String get paViewAll => 'View All';

  @override
  String get paVirtualCare => 'Virtual Care';

  @override
  String get paVirtualCareDesc =>
      'Care from home: messages, home visits and documents.';

  @override
  String get paVirtualCareIntro =>
      'Ways to get care without coming to the clinic.';

  @override
  String get paVitalsTrends => 'Vitals & Trends';

  @override
  String get paWeather => 'Weather';

  @override
  String get paWeightKg => 'Weight (kg)';

  @override
  String get paYesPlease => 'Yes, Please';

  @override
  String get paOnboardBookTitle => 'Book your visit';

  @override
  String get paOnboardBookBody =>
      'Choose a clinic or doctor and pick a time that suits you.';

  @override
  String get paOnboardRecordsTitle => 'Your records in one place';

  @override
  String get paOnboardRecordsBody =>
      'See your appointments, results and documents.';

  @override
  String get paOnboardReportsTitle => 'Reports made clearer';

  @override
  String get paOnboardReportsBody =>
      'Attach a MyHealth document and get a simple explanation. Not medical advice.';

  @override
  String get paChatLiveStatus => 'Live AI';

  @override
  String get paChatOfflineStatus => 'On-device assistant · no live AI';

  @override
  String paChatReportLabel(String title) {
    return 'Document: $title';
  }

  @override
  String get paViewOriginal => 'View original';

  @override
  String get paFutureWork => 'Future work';

  @override
  String get paFutureWorkBody =>
      'This is planned future work and is not part of this version of myhealth. Nothing is connected yet, so no information is shown here.';

  @override
  String get paCoreServices => 'Core services';

  @override
  String get paFutureExtensions => 'Future work extensions';

  @override
  String get paFutureExtensionsSubtitle =>
      'Outside the current project scope. Some already work; planned ones only explain what is coming.';

  @override
  String get paGroupWellbeing => 'Wellbeing extensions';

  @override
  String get paWearables => 'Wearables';

  @override
  String get paWaterTracking => 'Water tracking';

  @override
  String get paPharmacy => 'Pharmacy';

  @override
  String get paHealthRecordsDesc =>
      'Your visits, results and history in one place.';

  @override
  String get paDocumentsDesc =>
      'View and download documents from your care team.';

  @override
  String get paHomeVisitsDesc => 'Request a clinician visit at home.';

  @override
  String get paDrawerAccount => 'Account & preferences';

  @override
  String get paDrawerSupplementary => 'Supplementary account tools';

  @override
  String get paDrawerAbout => 'About & support';

  @override
  String get paAboutMyHealth => 'About myhealth';

  @override
  String get paAboutBody =>
      'myhealth lets patients view their records, book appointments, download documents and get short summaries of their documents. Senior project prototype with synthetic data.';

  @override
  String get paSettingsPreferences => 'Settings & Preferences';

  @override
  String get paVideoVisitsMode => 'Video visits';

  @override
  String get paAvailabilityLoading => 'Checking availability…';

  @override
  String get paAvailabilityError => 'Availability couldn\'t be loaded.';

  @override
  String get paAvailabilityUnknown => 'Availability not known.';

  @override
  String get paNoPublishedSchedule => 'No published schedule.';

  @override
  String paNoOpenTimes(int days) {
    return 'No open times in the next $days days.';
  }

  @override
  String paNextAvailable(String when, int count, int days) {
    return 'Next available $when · $count open times in the next $days days';
  }

  @override
  String get paAvailabilityNotGuaranteed =>
      'Times are checked again when you book.';

  @override
  String get paBookingInProgress => 'Confirming your booking…';

  @override
  String get paReviewPatient => 'Patient';

  @override
  String get paReviewSpecialty => 'Specialty';

  @override
  String get paReviewFacility => 'Facility';

  @override
  String get paReviewVisitMode => 'Visit mode';

  @override
  String get paReviewChangeTime => 'Change time';

  @override
  String get paReviewEditDetails => 'Edit clinic, doctor or visit type';

  @override
  String get paAskAboutReportHint => 'Ask what this document says…';

  @override
  String get paLeaveReport => 'Leave this report';

  @override
  String get paSourceOnDevice => 'On-device summary · not AI';

  @override
  String get paSourceLiveDraft => 'AI summary · checked against your document';

  @override
  String get paSourceNotInReport => 'Not stated in this document';

  @override
  String get paSourceUnavailable => 'Not connected';

  @override
  String get paSourceError => 'Couldn\'t answer';

  @override
  String get paLiveDraftDisclaimer =>
      'AI summary of what the document says — not medical advice.';

  @override
  String get paChatReportLiveStatus => 'Report AI connected · drafts';

  @override
  String get paPolicyLoadError => 'This document couldn\'t be loaded.';

  @override
  String paPolicyVersion(String version, String date) {
    return 'Version $version · updated $date';
  }

  @override
  String get paPolicyOpenItems => 'Still to be supplied by the owner';

  @override
  String get paPolicyDraftTitle =>
      'Draft for owner review — not the approved policy';

  @override
  String get paPolicyDraftBody =>
      'This text describes how the app works today. The operator has not yet approved or published it.';

  @override
  String get paOutOfRange => 'Out of range';

  @override
  String get paDownloadOriginal => 'Download';

  @override
  String get paEarlierResults => 'Compared with your earlier results';

  @override
  String get paIssuedDocumentsTitle => 'Documents';

  @override
  String get paIssuedDocumentsIntro =>
      'Official documents issued by your care team.';

  @override
  String get paDocumentsLoadError => 'Couldn\'t load your documents.';

  @override
  String get paNoIssuedDocuments => 'No issued documents yet';

  @override
  String get paNoIssuedDocumentsBody =>
      'Reports and certificates appear here once released.';

  @override
  String get paDocRevoked => 'Revoked or replaced';

  @override
  String get paDocReady => 'Official copy ready';

  @override
  String get paDocNotReady => 'PDF not ready';

  @override
  String get paDocNotReadyBody =>
      'The PDF isn\'t ready yet; contact the clinic if it stays this way.';

  @override
  String get paDocReplacement => 'Replacement version';

  @override
  String get paVerificationCode => 'Verification code';

  @override
  String get paViewDocument => 'View';

  @override
  String get paNewLabel => 'New';

  @override
  String get paHouseholdMembers => 'Household members';

  @override
  String get paHouseholdMembersBody =>
      'People without their own account you book visits for.';

  @override
  String get paNoConversationsTitle => 'No conversations yet';

  @override
  String get htScope =>
      'Future work describes project scope. Available tools below work now; they are not medical advice.';

  @override
  String get htWomensHealth => 'Women’s Health';

  @override
  String get htGeneralHealth => 'General Health';

  @override
  String get htOvulation => 'Ovulation Period';

  @override
  String get htDueDate => 'Delivery Due Date';

  @override
  String get htPregnancyUnavailable =>
      'This calculator is not implemented. No fertility or pregnancy prediction is made, and no pregnancy inputs are collected or saved.';

  @override
  String get htBmi => 'BMI and body surface area';

  @override
  String get htBmiDescription =>
      'General adult body-size estimates from height and weight. Not a diagnosis or a personal healthy-weight target.';

  @override
  String get htCalories => 'Calories';

  @override
  String get htBmr => 'Basal metabolic rate (BMR)';

  @override
  String get htMacros => 'Carbs, Protein & Fat';

  @override
  String get htNutritionReuse =>
      'Open the existing Nutrition calculator for estimated energy needs and macro targets. Nutrition stores its calculator inputs on this device.';

  @override
  String get htIdealWeight => 'Ideal Body Weight';

  @override
  String get htBodyFat => 'Body Fat';

  @override
  String get htBodyUnavailable =>
      'A validated calculator with suitable inputs and limitations is not implemented. This app does not calculate a single ideal weight or body-fat estimate here.';

  @override
  String get htBloodSugar => 'Blood Sugar';

  @override
  String get htCholesterol => 'Blood Cholesterol';

  @override
  String get htTriglycerides => 'Triglycerides';

  @override
  String get htConverterDescription =>
      'Convert units immediately. No tracking, risk assessment or saved history.';

  @override
  String get htOtherConverters => 'Weight, height and temperature';

  @override
  String get htSwap => 'Swap conversion direction';

  @override
  String get htInput => 'Enter a value';

  @override
  String get htResult => 'Converted value';

  @override
  String get htInvalidNumber =>
      'Enter a finite, nonnegative number using a decimal point or comma.';

  @override
  String get htConversionExplanation =>
      'Enter either unit and swap to reverse the conversion. The same physical value is preserved. Results are rounded for display; inputs are not saved.';

  @override
  String get htFactorGlucose => 'Glucose: 1 mmol/L ≈ 18.016 mg/dL.';

  @override
  String get htFactorCholesterol => 'Cholesterol: mg/dL × 0.0259 = mmol/L.';

  @override
  String get htFactorTriglycerides => 'Triglycerides: mg/dL × 0.0113 = mmol/L.';

  @override
  String get htCopy => 'Copy converted value';

  @override
  String get htCopied => 'Converted value copied';

  @override
  String get htCallAmbulance => 'Call Ambulance — 999';

  @override
  String get htCallDescription =>
      'Bahrain emergency number. Opens your device’s phone action; myhealth does not dispatch an ambulance.';

  @override
  String get htPhoneUnavailable =>
      'The phone action could not open. Use your phone to call 999 in Bahrain. Outside Bahrain, use the local emergency number.';

  @override
  String get htEmergencyRegion =>
      'For emergencies in Bahrain, call 999. Outside Bahrain, use the local emergency number. Do not wait for an app response.';

  @override
  String get htNearestEr => 'Nearest ER';

  @override
  String get htNearestErUnavailable =>
      'No verified emergency-facility directory, coordinates or directions integration is configured. myhealth cannot identify the nearest ER.';

  @override
  String get htRapidResponse => 'Rapid Response Team';

  @override
  String get htRapidUnavailable =>
      'No authorized rapid-response or clinical dispatch service is connected. This entry cannot request a team.';

  @override
  String get htEmergencyCheckIn => 'Emergency Check-In';

  @override
  String get htCheckInUnavailable =>
      'No emergency check-in backend is connected. myhealth cannot reserve emergency capacity, skip queues or waive payment.';

  @override
  String get htSelectHospital => 'Select Hospital';

  @override
  String get htSearchHospital => 'Search hospitals';

  @override
  String get htAllFacilities => 'All facilities';

  @override
  String get htConfiguredFacilities => 'Configured facilities';

  @override
  String get htNoHospitals =>
      'No hospital directory is configured in this environment. Departments are not separate hospitals. Locations and distances are unavailable.';

  @override
  String get htSearchUnavailable =>
      'Hospital search will be available when a verified facility directory is configured.';

  @override
  String get htUseClinic => 'Browse existing clinic departments';

  @override
  String get htDoctorDetails => 'Clinician details';

  @override
  String get htSearch => 'Search';

  @override
  String get htDoctorIntro =>
      'Search the published clinician directory by name or specialty, then check fresh availability before booking.';

  @override
  String get htPreviousShortcuts => 'Previous shortcuts';

  @override
  String get htNextShortcuts => 'Next shortcuts';

  @override
  String get paPreviousServices => 'Previous services';

  @override
  String get paNextServices => 'Next services';

  @override
  String get htEmergencyTitle => 'Emergency Services';

  @override
  String get htDepartmentUnavailable =>
      'Department filters could not load. Name and specialty search still work.';

  @override
  String get splashWelcome => 'Welcome';

  @override
  String get splashLoadingLabel => 'Loading myhealth';

  @override
  String get splashSlowTitle => 'This is taking longer than usual';

  @override
  String get splashSlowBody =>
      'myhealth is still setting up. Check your connection or browser storage settings, then try again.';

  @override
  String onboardingProgress(int current, int total) {
    return 'Page $current of $total';
  }

  @override
  String get paHealthTrackers => 'Health Trackers';

  @override
  String get svcLearnFutureWork => 'About Future work';

  @override
  String get svcViewVitals => 'View Vitals';

  @override
  String get svcNotFound => 'This service could not be found.';

  @override
  String get svcBloodDonationTitle =>
      'Blood donation information is planned for myhealth';

  @override
  String get svcBloodDonationBody =>
      'A future version may share blood donation information from the hospital. Donor registration, eligibility checks and donation appointments are not available in this version.';

  @override
  String get svcEReferralTitle =>
      'Electronic referrals are planned for myhealth';

  @override
  String get svcEReferralBody =>
      'A future version may let clinicians send and track referrals electronically. myhealth cannot send records to another hospital, and no referral integration is connected yet.';

  @override
  String get svcCheckupTitle =>
      'Health checkup packages are planned for myhealth';

  @override
  String get svcCheckupBody =>
      'No checkup package is set up for booking yet. You can still book a regular appointment with a doctor from Book appointment.';

  @override
  String get svcWaterTitle => 'Water intake tracking is planned for myhealth';

  @override
  String get svcWaterBody =>
      'A future version may let you log how much water you drink. Water tracking is not available in this version.';

  @override
  String get svcTrackersTitle =>
      'Review the vitals recorded in your health record';

  @override
  String get svcTrackersBody =>
      'See blood pressure, heart rate, temperature, weight, oxygen saturation and glucose readings saved in myhealth, with trends over time. Live or continuous monitoring is not available.';

  @override
  String get svcWatchesTitle =>
      'Smartwatch connections are planned for myhealth';

  @override
  String get svcWatchesBody =>
      'A future version may connect supported smartwatches. No device integration or permissions exist in this version, so nothing is synced.';

  @override
  String get htIdealWeightDesc =>
      'Estimate a reference weight for your height, with the healthy-weight range.';

  @override
  String get htBodyFatDesc =>
      'Estimate body-fat percentage from tape measurements.';

  @override
  String get htDueDateDesc =>
      'Estimate a due date from the first day of your last period.';

  @override
  String get htOvulationDesc =>
      'Estimate your next ovulation and likely fertile days.';

  @override
  String get htSexLabel => 'Sex used by the formula';

  @override
  String get htMale => 'Male';

  @override
  String get htFemale => 'Female';

  @override
  String get htNeckCm => 'Neck (cm)';

  @override
  String get htWaistCm => 'Waist at navel (cm)';

  @override
  String get htHipCm => 'Hips at widest (cm)';

  @override
  String get htLmpLabel => 'First day of last period';

  @override
  String get htPickDate => 'Choose date';

  @override
  String get htCycleLabel => 'Usual cycle length (days, 21–35)';

  @override
  String get htEstimate => 'Estimate';

  @override
  String get htIdealDevine => 'Reference weight (Devine)';

  @override
  String get htHealthyRange =>
      'Healthy-weight range for your height (BMI 18.5–24.9)';

  @override
  String get htBodyFatResult => 'Estimated body fat';

  @override
  String get htDueResult => 'Estimated due date';

  @override
  String htGestation(String weeks, String days) {
    return 'About $weeks weeks $days days today';
  }

  @override
  String get htOvulationResult => 'Estimated ovulation';

  @override
  String get htFertileWindow => 'Likely fertile days';

  @override
  String get htNextPeriod => 'Next period expected';

  @override
  String get htInvalidInput =>
      'Check the values. This estimate only works for adults within the ranges shown.';

  @override
  String get htPregnancyLimits =>
      'For regular 21–35 day cycles only. Calendar estimates can be off by a week or more. This is not a pregnancy test or contraception; confirm pregnancy dating with your clinician. Nothing you enter is saved.';

  @override
  String get htBodyLimits =>
      'For adults. Tape-measure and height formulas can differ from clinical body-composition tests and do not suit pregnancy, amputation or very muscular builds. Nothing you enter is saved.';

  @override
  String htMethod(String method) {
    return 'Method: $method';
  }

  @override
  String get encStageDraft => 'Draft — not yet signed';

  @override
  String get encStageAwaitingSignature =>
      'Draft saved — awaiting a doctor\'s signature';

  @override
  String get encStageSaveFailed =>
      'Save failed — your latest changes are not saved';

  @override
  String get encStageSigned => 'Signed and completed';

  @override
  String get encStageNotStarted => 'Visit not started';

  @override
  String get encOpenVisit => 'Visit';

  @override
  String encResponsible(String name) {
    return 'Responsible: $name';
  }

  @override
  String get encYou => 'you';

  @override
  String encPatientRef(String id) {
    return 'ID $id';
  }

  @override
  String get doctorsNotesHeader => 'Doctor\'s notes';

  @override
  String get doseLabel => 'Dose';

  @override
  String get frequencyLabel => 'Frequency';

  @override
  String get quantityLabel => 'Quantity';

  @override
  String get enterPositiveWholeNumber => 'Enter a positive whole number';

  @override
  String get sickLeaveHeader => 'Sick leave';

  @override
  String sickLeaveAwaitingApproval(int days) {
    return '$days days requested · waiting for admin approval';
  }

  @override
  String sickLeaveApprovedNote(String from, String to) {
    return 'Approved · $from – $to';
  }

  @override
  String sickLeaveRejectedNote(String reason) {
    return 'Not approved: $reason';
  }

  @override
  String get sickLeaveRequestsTitle => 'Sick leave requests';

  @override
  String get sickLeaveRequestsAction => 'Sick leave';

  @override
  String sickLeaveRequestsActionWithCount(int count) {
    return 'Sick leave ($count)';
  }

  @override
  String get noSickLeaveRequests => 'No sick leave requests are waiting.';

  @override
  String sickLeaveRequestedBy(String name) {
    return 'Requested by $name';
  }

  @override
  String sickLeaveDates(String from, String to, int days) {
    return '$from – $to · $days days';
  }

  @override
  String get approveAction => 'Approve';

  @override
  String get sickLeaveApprovedSnackbar =>
      'Approved. The patient has been told.';

  @override
  String get sickLeaveRejectedSnackbar => 'Rejected. The doctor has been told.';

  @override
  String get rejectSickLeaveTitle => 'Reject this sick leave?';

  @override
  String get rejectReasonHint => 'Why isn\'t it approved?';

  @override
  String get faqTitle => 'Frequently Asked Questions';

  @override
  String get faqButtonMessageDoctor => 'Message my doctor';

  @override
  String get faqButtonBook => 'Book an appointment';

  @override
  String get faqButtonRecords => 'Open Records';

  @override
  String get faqButtonAssistant => 'Open the assistant';

  @override
  String get faqQ1 => 'How do I book an appointment?';

  @override
  String get faqA1 =>
      'Open Appointment (in the bottom bar or the side menu) and tap Book now for the soonest opening, or Schedule to pick a date. You can also start from Book Appointment in Services. Nothing is booked until you confirm it.';

  @override
  String get faqQ2 => 'How do I message my doctor?';

  @override
  String get faqA2 =>
      'Open Messages, tap New message and choose the doctor. You can message doctors you have had a completed visit with.';

  @override
  String get faqQ3 => 'Where can I find my medical records?';

  @override
  String get faqA3 =>
      'Open Records. Your reports, results, documents and the files you upload are listed there. Tap one to see it and open the original file.';

  @override
  String get faqQ4 => 'How do I upload a document for a summary?';

  @override
  String get faqA4 =>
      'Open Care Navigator, tap the paperclip and choose a file. When the card says Ready, tap Summarize. Care Navigator reads the document on your device.';

  @override
  String get faqQ5 => 'Which document formats and sizes are supported?';

  @override
  String get faqA5 =>
      'PDF, Word (.docx and .doc) and plain text (.txt) files, up to 20 MB. Password-protected files and scanned PDFs without selectable text can\'t be read. Text files must be UTF-8 (or UTF-16 with a byte-order mark).';

  @override
  String get faqQ6 => 'How do I check reading progress?';

  @override
  String get faqA6 =>
      'The attachment card shows when Care Navigator checks and reads the document. On the web, you can follow the page number while the app reads a scanned PDF. Your document stays on the device.';

  @override
  String get faqQ7 => 'What should I do if a document can\'t be read?';

  @override
  String get faqA7 =>
      'Check the reason on the attachment card or below the summary. Try a clearer scan, a searchable PDF, a Word file or a UTF-8 text file. Tap × to remove the attachment.';

  @override
  String get faqQ8 => 'Why is the AI unavailable?';

  @override
  String get faqA8 =>
      'The top of the assistant shows its status. Live AI needs the MyHealth AI service, which may not be set up in this version of the app, or may be unreachable or busy — tap Check again to retry. Meanwhile the assistant still guides you around the app and makes a basic summary on your device.';

  @override
  String get faqQ9 => 'Can the AI answer medical questions?';

  @override
  String get faqA9 =>
      'No. This assistant helps you use the app and summarizes what your uploaded document says. For medical questions, please message your doctor or book an appointment.';

  @override
  String get faqQ10 =>
      'Does the document summary replace a doctor’s consultation?';

  @override
  String get faqA10 =>
      'No. The summary only repeats what your document says, and it may be incomplete. Please discuss your document with your doctor.';

  @override
  String get recordsSortFilter => 'Filter';

  @override
  String get recordsNewestFirst => 'Newest first';

  @override
  String get recordsOldestFirst => 'Oldest first';

  @override
  String get appointmentHistoryTitle => 'Appointment History';

  @override
  String get viewAllAppointments => 'View all appointments';

  @override
  String get previousDepartments => 'Previous departments';

  @override
  String get nextDepartments => 'Next departments';

  @override
  String get dentalDepartmentDescription =>
      'Teeth, gums, and oral health care.';

  @override
  String get appointmentStatusCheckedIn => 'Checked in';

  @override
  String get visitReportUnavailable =>
      'A visit report is unavailable for this appointment.';

  @override
  String get visitReportRenderFailed =>
      'The report was saved. Its PDF could not be created.';

  @override
  String get recordedOutcome => 'Clinician outcome';

  @override
  String get legacyDischargeReport => 'Discharge report';

  @override
  String get clinicalResultPending => 'Result pending or unavailable';
}
