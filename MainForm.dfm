object frmMain: TfrmMain
  Left = 0
  Top = 0
  Caption = 'QuickReport RDP Test'
  ClientHeight = 318
  ClientWidth = 300
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = False
  Scaled = False
  OnCreate = FormCreate
  PixelsPerInch = 96
  TextHeight = 13
  object btnPrint: TButton
    Left = 30
    Top = 55
    Width = 110
    Height = 35
    Caption = 'Print'
    TabOrder = 0
    OnClick = btnPrintClick
  end
  object btnPreview: TButton
    Left = 160
    Top = 55
    Width = 110
    Height = 35
    Caption = 'Preview'
    TabOrder = 1
    OnClick = btnPreviewClick
  end
  object btnRawPrint: TButton
    Left = 30
    Top = 110
    Width = 240
    Height = 35
    Caption = 'Raw GDI Print (no QR)'
    TabOrder = 2
    OnClick = btnRawPrintClick
  end
end
