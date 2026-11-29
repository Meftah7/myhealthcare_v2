/// Reads attachments locally. Only a fixed generic test topic may reach the
/// AI gateway. Demo mode retains the original in local Records.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/data/contracts.dart';
import '../../../core/di.dart';
import '../../../core/failures.dart';
import '../../../core/result.dart';
import '../../../domain/enums.dart';
import '../../../domain/repositories/record_repository.dart';
import '../../../services/documents/document_text.dart';
import '../../../services/documents/scanned_pdf_ocr.dart';
import '../../auth/application/session.dart';
import '../../patient/application/patient_data_providers.dart';
import '../../records/application/records_providers.dart';
import 'care_navigator.dart';
import 'report_reader.dart';
import '../../../app/shared_mode.dart';

enum AttachmentStatus {
  validating,

  /// Reading the text on this device.
  reading,

  /// Read; waiting for the patient to tap Summarize.
  ready,

  /// Saving the original to Records on this device.
  saving,

  /// Creating a local summary, with a separate optional explanation.
  summarizing,
  complete,
  failed,
  cancelled,
}

/// Why an attachment failed.
enum AttachmentProblem { document, saveFailed }

class ChatAttachment {
  const ChatAttachment({
    required this.id,
    required this.fileName,
    required this.sizeBytes,
    required this.status,
    this.format,
    this.documentProblem,
    this.problem,
    this.charCount,
    this.extractionComplete = true,
    this.recordId,
    this.pageNumber,
    this.pageCount,
  });

  final String id;
  final String fileName;
  final int sizeBytes;
  final DocumentFormat? format;
  final AttachmentStatus status;

  final AttachmentProblem? problem;
  final DocumentProblem? documentProblem;

  /// Characters read from the document.
  final int? charCount;
  final bool extractionComplete;

  /// The record holding the original, once saved.
  final String? recordId;
  final int? pageNumber;
  final int? pageCount;

  bool get busy => switch (status) {
    AttachmentStatus.validating ||
    AttachmentStatus.reading ||
    AttachmentStatus.saving ||
    AttachmentStatus.summarizing => true,
    _ => false,
  };

  /// Summarize can be tapped: ready, or a summary step failed and can be
  /// retried without choosing the file again.
  bool get canSummarize =>
      status == AttachmentStatus.ready ||
      (status == AttachmentStatus.failed &&
          problem != AttachmentProblem.document &&
          charCount != null);

  ChatAttachment copyWith({
    AttachmentStatus? status,
    DocumentFormat? format,
    AttachmentProblem? problem,
    DocumentProblem? documentProblem,
    int? charCount,
    bool? extractionComplete,
    String? recordId,
    int? pageNumber,
    int? pageCount,
    bool clearProblem = false,
  }) => ChatAttachment(
    id: id,
    fileName: fileName,
    sizeBytes: sizeBytes,
    format: format ?? this.format,
    status: status ?? this.status,
    problem: clearProblem ? null : problem ?? this.problem,
    documentProblem: clearProblem
        ? null
        : documentProblem ?? this.documentProblem,
    charCount: charCount ?? this.charCount,
    extractionComplete: extractionComplete ?? this.extractionComplete,
    recordId: recordId ?? this.recordId,
    pageNumber: pageNumber ?? this.pageNumber,
    pageCount: pageCount ?? this.pageCount,
  );
}

class DocumentAttachment extends Notifier<ChatAttachment?> {
  int _generation = 0;
  Uint8List? _bytes;
  ExtractedDocument? _document;
  IdempotencyKey? _recordKey;
  String? _ocrRunId;
  Map<int, String> _scannedText = const {};
  bool _ocrAvailable = false;

  /// For tests: how the document is read.
  @visibleForTesting
  Future<ExtractedDocument> Function({
    required String fileName,
    required Uint8List bytes,
  })
  reader = ({required fileName, required bytes}) =>
      readDocument(fileName: fileName, bytes: bytes, allowImageOnly: true);

  @override
  ChatAttachment? build() {
    // A different account never sees (or completes) this attachment.
    ref.watch(currentUserProvider.select((u) => u?.id));
    _drop();
    ref.onDispose(_drop);
    return null;
  }

  void _drop() {
    _generation++;
    if (_ocrRunId case final id?) cancelScannedPdfOcr(id);
    _ocrRunId = null;
    _bytes = null;
    _document = null;
    _scannedText = const {};
    _ocrAvailable = false;
  }

  bool _current(int generation, String id) =>
      generation == _generation && state?.id == id;

  /// Attaches a picked file and reads it on the device. Replaces any
  /// current attachment (its work is cancelled). Never asks for a summary.
  Future<void> attach(String fileName, Uint8List bytes) async {
    remove();
    final generation = _generation;
    final id = const Uuid().v4();
    _recordKey = IdempotencyKey.generate();
    state = ChatAttachment(
      id: id,
      fileName: fileName,
      sizeBytes: bytes.length,
      format: DocumentFormat.forFileName(fileName),
      status: AttachmentStatus.validating,
    );
    final DocumentFormat format;
    try {
      format = checkDocument(fileName: fileName, bytes: bytes);
    } on DocumentReadException catch (e) {
      state = state!.copyWith(
        status: AttachmentStatus.failed,
        problem: AttachmentProblem.document,
        documentProblem: e.problem,
      );
      return;
    }
    state = state!.copyWith(status: AttachmentStatus.reading, format: format);
    try {
      final document = await reader(fileName: fileName, bytes: bytes);
      if (!_current(generation, id)) return;
      if (document.unreadablePages.isNotEmpty) {
        _ocrRunId = id;
        try {
          final pages = await readScannedPdfPages(
            bytes: bytes,
            pages: document.unreadablePages,
            id: id,
            onProgress: (page, total) {
              if (!_current(generation, id)) return;
              state = state!.copyWith(pageNumber: page, pageCount: total);
            },
          );
          if (!_current(generation, id)) return;
          _scannedText = Map.unmodifiable(pages);
          _ocrAvailable = true;
        } on Object {
          if (!_current(generation, id)) return;
        } finally {
          if (_ocrRunId == id) _ocrRunId = null;
        }
      }
      _bytes = bytes;
      _document = document;
      state = state!.copyWith(
        status: AttachmentStatus.ready,
        charCount:
            document.text.length +
            _scannedText.values.fold(0, (count, text) => count + text.length),
        extractionComplete: document.complete,
      );
    } on DocumentReadException catch (e) {
      if (!_current(generation, id)) return;
      state = state!.copyWith(
        status: AttachmentStatus.failed,
        problem: AttachmentProblem.document,
        documentProblem: e.problem,
      );
    }
  }

  /// Removes the attachment, cancelling anything in flight.
  void remove() {
    final attachment = state;
    if (attachment != null &&
        attachment.status == AttachmentStatus.summarizing) {
      ref
          .read(careNavigatorProvider.notifier)
          .cancelAttachmentExplanation(attachment.recordId ?? attachment.id);
    }
    _drop();
    if (attachment != null) state = null;
  }

  /// The patient tapped Summarize (or Retry after a summary step failed).
  Future<void> send() async {
    final current = state;
    final document = _document;
    final bytes = _bytes;
    final user = ref.read(currentUserProvider);
    if (current == null ||
        !current.canSummarize ||
        document == null ||
        bytes == null ||
        user == null ||
        !user.isPatient) {
      return;
    }
    final generation = _generation;
    final id = current.id;
    if (ref.read(sharedModeProvider) || !ref.read(appModeProvider).isDemo) {
      await _summarize(current, document, bytes, generation);
      return;
    }

    // 1. Keep the original in Records (once — a retry reuses the record).
    var recordId = current.recordId;
    if (recordId == null) {
      state = current.copyWith(
        status: AttachmentStatus.saving,
        clearProblem: true,
      );
      final title = current.fileName
          .replaceAll(RegExp(r'\.(pdf|docx?|txt)$', caseSensitive: false), '')
          .trim();
      final result = await ref
          .read(recordRepositoryProvider)
          .add(
            NewRecord(
              patientId: user.id,
              recordType: _recordTypeFor(document.text, title),
              title: title.isEmpty ? 'Uploaded document' : title,
              occurredAt: DateTime.now(),
              sourceFacility: reportIssuer(document.text) ?? 'Not stated',
              extractedText: document.text,
              uploadedByPatient: true,
              sourceFile: NewSourceFile(
                fileName: current.fileName,
                mimeType: document.format.mimeType,
                bytes: bytes,
              ),
              idempotencyKey: _recordKey,
            ),
          );
      if (!_current(generation, id)) return;
      switch (result) {
        case Ok(:final value):
          recordId = value.id;
        case Err(failure: DuplicateUploadFailure(recordId: final existing)):
          recordId = existing;
        case Err():
          state = state!.copyWith(
            status: AttachmentStatus.failed,
            problem: AttachmentProblem.saveFailed,
          );
          return;
      }
      ref
        ..invalidate(recordsHistoryProvider)
        ..invalidate(patientTimelinePageProvider);
      state = state!.copyWith(recordId: recordId);
    }
    final record =
        (await ref.read(recordRepositoryProvider).byId(recordId)).valueOrNull;
    if (!_current(generation, id)) return;
    if (record == null) {
      state = state!.copyWith(
        status: AttachmentStatus.failed,
        problem: AttachmentProblem.saveFailed,
      );
      return;
    }

    await _summarize(
      current,
      document,
      bytes,
      generation,
      recordId: record.id,
      title: record.title,
    );
  }

  Future<void> _summarize(
    ChatAttachment attachment,
    ExtractedDocument document,
    Uint8List bytes,
    int generation, {
    String? recordId,
    String? title,
  }) async {
    if (!_current(generation, attachment.id)) return;
    state = state!.copyWith(
      status: AttachmentStatus.summarizing,
      clearProblem: true,
    );
    await ref
        .read(careNavigatorProvider.notifier)
        .showLocalAttachment(
          id: recordId ?? attachment.id,
          title: title ?? attachment.fileName,
          text: document.text,
          partial: !document.complete,
          stored: recordId != null,
          originalPdf: document.format == DocumentFormat.pdf ? bytes : null,
          unreadablePages: [
            for (final page in document.unreadablePages)
              if (!_scannedText.containsKey(page)) page,
          ],
          scannedText: _scannedText,
          ocrAvailable: _ocrAvailable,
        );
    _finish(generation, attachment.id);
  }

  void _finish(int generation, String id) {
    if (!_current(generation, id)) return;
    state = state!.copyWith(status: AttachmentStatus.complete);
    // The summary is in the conversation now; the card goes away.
    _drop();
    state = null;
  }

  static RecordType _recordTypeFor(String text, String title) {
    final t = '$title ${text.length > 3000 ? text.substring(0, 3000) : text}'
        .toLowerCase();
    if (RegExp(r'x-ray|xray|\bmri\b|\bct\b|ultrasound|radiolog').hasMatch(t)) {
      return RecordType.imaging;
    }
    if (t.contains('discharge')) return RecordType.discharge;
    if (RegExp(r'prescription|\brx\b').hasMatch(t)) {
      return RecordType.prescription;
    }
    if (t.contains('referral')) return RecordType.referral;
    if (t.contains('vaccin')) return RecordType.vaccination;
    if (RegExp(
      r'laborator|\blab\b|blood|panel|hba1c|glucose|hemoglobin',
    ).hasMatch(t)) {
      return RecordType.labResult;
    }
    return RecordType.visitNote;
  }
}

final documentAttachmentProvider =
    NotifierProvider<DocumentAttachment, ChatAttachment?>(
      DocumentAttachment.new,
    );

/// A plain "3.4 MB" / "820 KB" size.
String formatFileSize(int bytes) {
  if (bytes >= 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  if (bytes >= 1024) return '${(bytes / 1024).ceil()} KB';
  return '$bytes B';
}
