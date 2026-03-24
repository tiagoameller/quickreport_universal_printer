program QRTest;

uses
  Forms,
  MainForm in 'MainForm.pas' {frmMain},
  ReportForm in 'ReportForm.pas' {foReport};

{$R *.res}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
end.
