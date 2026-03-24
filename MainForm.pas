unit MainForm;

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Dialogs, StdCtrls, QuickRpt, QRCtrls, ExtCtrls;

type
  TfrmMain = class(TForm)
    btnPrint: TButton;
    btnPreview: TButton;
    btnRawPrint: TButton;
    procedure FormCreate(Sender: TObject);
    procedure btnPrintClick(Sender: TObject);
    procedure btnPreviewClick(Sender: TObject);
    procedure btnRawPrintClick(Sender: TObject);
  private
    FLog: TStringList;
    procedure Log(const Msg: string);
    procedure FlushLog;
    procedure SyncPrinterDevMode;
    procedure LogDevMode(const Tag: string; hDM: THandle);
    procedure LogQRSettings(const Tag: string);
  end;

var
  frmMain: TfrmMain;

implementation

uses ReportForm, Printers;

{$R *.dfm}

{ ── Logging helpers ─────────────────────────────────────────────────────────── }

procedure TfrmMain.Log(const Msg: string);
begin
  FLog.Add(FormatDateTime('hh:nn:ss.zzz', Now) + '  ' + Msg);
end;

procedure TfrmMain.FlushLog;
var
  LogPath: string;
begin
  LogPath := IncludeTrailingPathDelimiter(GetEnvironmentVariable('TEMP'))
             + 'QRDebug.log';
  FLog.SaveToFile(LogPath);
  ShowMessage('Log written to: ' + LogPath + #13#10#13#10
    + FLog.Text);
end;

procedure TfrmMain.LogDevMode(const Tag: string; hDM: THandle);
var
  pDM: PDevMode;
begin
  Log(Tag + ': hDevMode=' + IntToStr(hDM));
  if hDM = 0 then
  begin
    Log(Tag + ': DEVMODE handle is NULL');
    Exit;
  end;
  pDM := GlobalLock(hDM);
  if pDM = nil then
  begin
    Log(Tag + ': GlobalLock returned nil');
    Exit;
  end;
  try
    Log(Tag + ': dmSize='        + IntToStr(pDM^.dmSize));
    Log(Tag + ': dmPaperSize='   + IntToStr(pDM^.dmPaperSize)
                                 + '  (A4=9)');
    Log(Tag + ': dmOrientation=' + IntToStr(pDM^.dmOrientation)
                                 + '  (Portrait=1, Landscape=2)');
    Log(Tag + ': dmFields=0x'    + IntToHex(pDM^.dmFields, 8));
    Log(Tag + ': dmPaperWidth='  + IntToStr(pDM^.dmPaperWidth)
                                 + '  dmPaperLength=' + IntToStr(pDM^.dmPaperLength));
  finally
    GlobalUnlock(hDM);
  end;
end;

procedure TfrmMain.LogQRSettings(const Tag: string);
var
  QR: TQuickRep;
begin
  QR := foReport.QuickRep;
  Log(Tag + ': QR.Page.PaperSize='   + IntToStr(Ord(QR.Page.PaperSize)));
  Log(Tag + ': QR.Page.Orientation=' + IntToStr(Ord(QR.Page.Orientation))
                                     + '  (Portrait=0)');
  Log(Tag + ': QR.Page.Width='       + FloatToStr(QR.Page.Width));
  Log(Tag + ': QR.Page.Length='      + FloatToStr(QR.Page.Length));
  Log(Tag + ': UseStandardprinter='  +
      BoolToStr(QR.PrinterSettings.UseStandardprinter, True));
  Log(Tag + ': PrintMetaFile='  +
      BoolToStr(QR.PrinterSettings.PrintMetaFile, True));
end;

{ ── FormCreate ──────────────────────────────────────────────────────────────── }

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  FLog := TStringList.Create;
  foReport := TfoReport.Create(Self);
  Log('App started. Printer count=' + IntToStr(Printer.Printers.Count));
  Log('Active printer: ' + Printer.Printers[Printer.PrinterIndex]);
end;

{ ── SyncPrinterDevMode ───────────────────────────────────────────────────────── }

procedure TfrmMain.SyncPrinterDevMode;
const
  REPORT_PAPER_SIZE  = DMPAPER_A4;
  REPORT_ORIENTATION = DMORIENT_PORTRAIT;
var
  Device, Driver, Port: array[0..255] of Char;
  hDevMode: THandle;
  hNewDM: HGLOBAL;
  pDM: PDevMode;
begin
  Log('--- SyncPrinterDevMode enter ---');
  Printer.GetPrinter(PChar(@Device), PChar(@Driver), PChar(@Port), hDevMode);
  Log('GetPrinter: Device="' + Device + '" Driver="' + Driver
      + '" Port="' + Port + '"');
  LogDevMode('BEFORE patch', hDevMode);

  if hDevMode <> 0 then
  begin
    pDM := GlobalLock(hDevMode);
    if pDM <> nil then
    try
      pDM^.dmPaperSize   := REPORT_PAPER_SIZE;
      pDM^.dmOrientation := REPORT_ORIENTATION;
      pDM^.dmFields      := pDM^.dmFields or DM_PAPERSIZE or DM_ORIENTATION;
      Log('Patched existing DEVMODE in-place');
    finally
      GlobalUnlock(hDevMode);
    end;
    LogDevMode('AFTER patch (in-place)', hDevMode);
  end
  else
  begin
    Log('hDevMode=0 — allocating fresh DEVMODE');
    hNewDM := GlobalAlloc(GHND, SizeOf(TDevMode));
    if hNewDM = 0 then
    begin
      Log('GlobalAlloc FAILED');
      Exit;
    end;
    pDM := GlobalLock(hNewDM);
    if pDM = nil then
    begin
      Log('GlobalLock on new block FAILED');
      GlobalFree(hNewDM);
      Exit;
    end;
    try
      pDM^.dmSize        := SizeOf(TDevMode);
      pDM^.dmPaperSize   := REPORT_PAPER_SIZE;
      pDM^.dmOrientation := REPORT_ORIENTATION;
      pDM^.dmFields      := DM_PAPERSIZE or DM_ORIENTATION;
    finally
      GlobalUnlock(hNewDM);
    end;
    Log('Calling SetPrinter with new DEVMODE handle=' + IntToStr(hNewDM));
    Printer.SetPrinter(PChar(@Device), PChar(@Driver), PChar(@Port), hNewDM);
    Printer.GetPrinter(PChar(@Device), PChar(@Driver), PChar(@Port), hDevMode);
    LogDevMode('AFTER SetPrinter re-read', hDevMode);
  end;

  Log('--- SyncPrinterDevMode exit ---');
end;

{ ── Print button ─────────────────────────────────────────────────────────────── }

{ We bypass QuickRep.Print entirely and drive the GDI job ourselves.
  Reason: QR.Print (in all UseStandardprinter/PrintMetaFile combinations) calls
  DocumentProperties internally to query/validate paper size.  novaPDF/Universal
  Printer reacts to DocumentProperties by allocating a job context and creating a
  temp PDF path.  When StartDoc is then called, a second context is opened.
  TSplus can only track one context, the orphaned temp file triggers "file not
  found".  Our raw-GDI path (which raw-GDI test confirmed works) never calls
  DocumentProperties, so only one context is ever created. }
procedure TfrmMain.btnPrintClick(Sender: TObject);
var
  hDM: THandle;
  Device, Driver, Port: array[0..255] of Char;
  pDM: PDevMode;
  DC: HDC;
  DocInfo: TDocInfo;
  JobID: Integer;
  Page: Integer;
  QR: TQuickRep;
begin
  Log('=== btnPrintClick (raw GDI + QR canvas render) ===');
  QR := foReport.QuickRep;
  LogQRSettings('QR state');

  { ── 1. Patch DEVMODE (same as before) ── }
  SyncPrinterDevMode;

  { ── 2. Create printer DC via raw GDI — NO DocumentProperties call ── }
  Printer.GetPrinter(PChar(@Device), PChar(@Driver), PChar(@Port), hDM);
  Log('Device="' + Device + '" Driver="' + Driver + '" Port="' + Port + '"');
  Log('hDevMode=' + IntToStr(hDM));

  pDM := nil;
  if hDM <> 0 then
    pDM := GlobalLock(hDM);

  DC := CreateDC(Driver, Device, Port, pDM);

  if hDM <> 0 then GlobalUnlock(hDM);

  if DC = 0 then
  begin
    Log('CreateDC FAILED — aborting');
    FlushLog;
    Exit;
  end;
  Log('CreateDC OK. DC=' + IntToStr(DC)
      + '  HORZSIZE=' + IntToStr(GetDeviceCaps(DC, HORZSIZE))
      + 'mm  VERTSIZE=' + IntToStr(GetDeviceCaps(DC, VERTSIZE)) + 'mm');

  { ── 3. Start the GDI job ── }
  FillChar(DocInfo, SizeOf(DocInfo), 0);
  DocInfo.cbSize      := SizeOf(TDocInfo);
  DocInfo.lpszDocName := PChar(QR.ReportTitle);
  DocInfo.lpszOutput  := nil;

  Log('Calling StartDoc...');
  JobID := StartDoc(DC, DocInfo);
  Log('StartDoc JobID=' + IntToStr(JobID));
  if JobID <= 0 then
  begin
    DeleteDC(DC);
    Log('StartDoc FAILED');
    FlushLog;
    Exit;
  end;

  { ── 4. Prepare QR (render to internal page list, no printer involved) ── }
  Log('Calling QR.Prepare...');
  try
    QR.Prepare;
    Log('QR.Prepare OK. Pages=' + IntToStr(QR.QRPrinter.PageCount));
  except
    on E: Exception do
    begin
      Log('EXCEPTION in QR.Prepare: ' + E.Message);
      AbortDoc(DC);
      DeleteDC(DC);
      FlushLog;
      Exit;
    end;
  end;

  { ── 5. Print each prepared page onto our DC ── }
  try
    for Page := 1 to QR.QRPrinter.PageCount do
    begin
      Log('StartPage ' + IntToStr(Page));
      StartPage(DC);
      { Play the prepared metafile onto our raw DC }
      PlayEnhMetaFile(DC, QR.QRPrinter.GetPage(Page).Handle,
        Rect(0, 0, GetDeviceCaps(DC, HORZRES), GetDeviceCaps(DC, VERTRES)));
      Log('EndPage ' + IntToStr(Page));
      EndPage(DC);
    end;
  except
    on E: Exception do
    begin
      Log('EXCEPTION rendering page: ' + E.Message);
      AbortDoc(DC);
      DeleteDC(DC);
      FlushLog;
      Exit;
    end;
  end;

  { ── 6. Finish the job ── }
  Log('Calling EndDoc...');
  EndDoc(DC);
  DeleteDC(DC);
  Log('Print complete — no DocumentProperties, no ResetDC');

  FlushLog;
end;

{ Raw GDI print — no QuickReport involved at all.
  If this ALSO triggers the UniversalPrinter error: root cause is TSplus/novaPDF
  configuration, not our Delphi/QR code (contact TSplus support).
  If this succeeds: QR is still issuing a problematic API call somewhere. }
procedure TfrmMain.btnRawPrintClick(Sender: TObject);
var
  PrinterName: string;
  hDM: THandle;
  Device, Driver, Port: array[0..255] of Char;
  pDM: PDevMode;
  DC: HDC;
  DocInfo: TDocInfo;
  JobID: Integer;
  OldFont: HFONT;
  TestFont: HFONT;
  LF: TLogFont;
begin
  Log('=== btnRawPrintClick (raw GDI, no QR) ===');

  PrinterName := Printer.Printers[Printer.PrinterIndex];
  Log('Printer: "' + PrinterName + '"');

  Printer.GetPrinter(PChar(@Device), PChar(@Driver), PChar(@Port), hDM);
  Log('Device="' + Device + '" Driver="' + Driver + '" Port="' + Port + '"');
  Log('hDevMode=' + IntToStr(hDM));

  pDM := nil;
  if hDM <> 0 then
  begin
    pDM := GlobalLock(hDM);
    if pDM <> nil then
    begin
      pDM^.dmPaperSize   := DMPAPER_A4;
      pDM^.dmOrientation := DMORIENT_PORTRAIT;
      pDM^.dmFields      := pDM^.dmFields or DM_PAPERSIZE or DM_ORIENTATION;
    end;
  end;

  DC := CreateDC(Driver, Device, Port, pDM);

  if hDM <> 0 then GlobalUnlock(hDM);

  if DC = 0 then
  begin
    Log('CreateDC FAILED');
    FlushLog;
    Exit;
  end;
  Log('CreateDC OK. DC=' + IntToStr(DC));
  Log('DC HORZSIZE(mm)=' + IntToStr(GetDeviceCaps(DC, HORZSIZE))
      + '  VERTSIZE(mm)=' + IntToStr(GetDeviceCaps(DC, VERTSIZE)));

  FillChar(DocInfo, SizeOf(DocInfo), 0);
  DocInfo.cbSize      := SizeOf(TDocInfo);
  DocInfo.lpszDocName := 'RawGDI Test - no ResetDC';
  DocInfo.lpszOutput  := nil;

  Log('Calling StartDoc...');
  JobID := StartDoc(DC, DocInfo);
  Log('StartDoc returned JobID=' + IntToStr(JobID));
  if JobID <= 0 then
  begin
    DeleteDC(DC);
    Log('StartDoc FAILED');
    FlushLog;
    Exit;
  end;

  Log('Calling StartPage...');
  StartPage(DC);

  FillChar(LF, SizeOf(LF), 0);
  LF.lfHeight   := -MulDiv(14, GetDeviceCaps(DC, LOGPIXELSY), 72);
  LF.lfFaceName := 'Arial';
  TestFont := CreateFontIndirect(LF);
  OldFont  := SelectObject(DC, TestFont);
  SetBkMode(DC, TRANSPARENT);
  TextOut(DC, 300, 300, 'Raw GDI test - no ResetDC', 25);
  SelectObject(DC, OldFont);
  DeleteObject(TestFont);

  Log('Calling EndPage...');
  EndPage(DC);
  Log('Calling EndDoc...');
  EndDoc(DC);
  Log('EndDoc returned — job submitted');
  DeleteDC(DC);
  Log('Raw GDI print complete. No ResetDC was called.');

  FlushLog;
end;

{ ── Preview button ───────────────────────────────────────────────────────────── }

procedure TfrmMain.btnPreviewClick(Sender: TObject);
begin
  foReport.QuickRep.Preview;
end;

end.
