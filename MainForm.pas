unit MainForm;

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Dialogs, StdCtrls, QuickRpt, QRCtrls, ExtCtrls;

type
  TfrmMain = class(TForm)
    btnPrint: TButton;
    btnPreview: TButton;
    procedure FormCreate(Sender: TObject);
    procedure btnPrintClick(Sender: TObject);
    procedure btnPreviewClick(Sender: TObject);
  private
    { Pre-syncs the active printer DEVMODE to the report's paper settings so
      QuickReport does not issue a ResetDC call mid-job, which causes
      novaPDF / UniversalPrinter to fail in RDP sessions. }
    procedure SyncPrinterDevMode;
  end;

var
  frmMain: TfrmMain;

implementation

uses ReportForm, Printers;

{$R *.dfm}

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  foReport := TfoReport.Create(Self);
end;

procedure TfrmMain.SyncPrinterDevMode;
const
  REPORT_PAPER_SIZE  = DMPAPER_A4;        // QuickRep.Page.PaperSize  = A4
  REPORT_ORIENTATION = DMORIENT_PORTRAIT;  // QuickRep.Page.Orientation = poPortrait
var
  Device, Driver, Port: array[0..255] of Char;
  hDevMode: THandle;
  pDM: PDevMode;
begin
  Printer.GetPrinter(PChar(@Device), PChar(@Driver), PChar(@Port), hDevMode);
  ShowMessage('hDevMode: '+IntToStr(hDevMode));
  if hDevMode = 0 then
    Exit;
  pDM := GlobalLock(hDevMode);
  try
    if pDM = nil then
    begin
      ShowMessage('pDM is nil');
      Exit;
    end;
    pDM^.dmPaperSize   := REPORT_PAPER_SIZE;
    pDM^.dmOrientation := REPORT_ORIENTATION;
    pDM^.dmFields      := pDM^.dmFields or DM_PAPERSIZE or DM_ORIENTATION;
  finally
    GlobalUnlock(hDevMode);
  end;
  Printer.SetPrinter(PChar(@Device), PChar(@Driver), PChar(@Port), hDevMode);
end;

procedure TfrmMain.btnPrintClick(Sender: TObject);
begin
  SyncPrinterDevMode;
//  foReport.QuickRep.PrinterSetup;
//  if foReport.QuickRep.Tag = 0 then
    foReport.QuickRep.Print
  ;
end;

procedure TfrmMain.btnPreviewClick(Sender: TObject);
begin
  foReport.QuickRep.Preview;
end;

end.
