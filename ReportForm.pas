unit ReportForm;

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Dialogs, QuickRpt, QRCtrls, ExtCtrls;

type
  TfoReport = class(TForm)
    QuickRep: TQuickRep;
    qrbTitle: TQRBand;
    qrLabelTitle: TQRLabel;
    qrbDetail: TQRBand;
    qrLabelDetail: TQRLabel;
    qrbSummary: TQRBand;
    qrLabelSummary: TQRLabel;
    procedure FormCreate(Sender: TObject);
    procedure QuickRepNeedData(Sender: TObject; var MoreData: Boolean);
  private
    FLineCounter: Integer;
  end;

var
  foReport: TfoReport;

implementation

{$R *.dfm}

procedure TfoReport.FormCreate(Sender: TObject);
begin
  FLineCounter := 0;
end;

procedure TfoReport.QuickRepNeedData(Sender: TObject; var MoreData: Boolean);
begin
  Inc(FLineCounter);
  MoreData := FLineCounter < 10;
end;

end.
