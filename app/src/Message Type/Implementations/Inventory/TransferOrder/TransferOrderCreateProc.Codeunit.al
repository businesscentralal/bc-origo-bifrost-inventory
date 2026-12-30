namespace Origo.Bifrost.Inventory;

using Microsoft.Inventory.Transfer;
using Origo.Bifrost;

/// <summary>
/// Isolated write for Inventory.TransferOrder.Create, run through Codeunit.Run so that a refusal or a failure while the
/// order is created leaves no header and no line. The Impl has already checked the request.
/// </summary>
codeunit 10076967 "Transfer Order Create Proc ori"
{
    Access = Internal;
    TableNo = "Message Argument ori";

    var
        StagedInput: Codeunit "Transfer Create Staged ori";
        Lines: JsonArray;
        TransferFromCode: Code[10];
        TransferToCode: Code[10];
        InTransitCode: Code[10];
        ExternalDocNo: Code[35];
        PostingDate: Date;
        ShipmentDate: Date;
        ReceiptDate: Date;
        DirectTransfer: Boolean;
        HasLines: Boolean;

    trigger OnRun()
    begin
        CreateOrder(Rec);
    end;

    /// <summary>Sets the header values of the order to create.</summary>
    /// <param name="NewTransferFromCode">Location the items are sent from.</param>
    /// <param name="NewTransferToCode">Location that receives the items.</param>
    /// <param name="NewInTransitCode">In-transit location; not used for a direct transfer.</param>
    /// <param name="NewDirectTransfer">Creates a direct transfer.</param>
    /// <param name="NewExternalDocNo">External document number, or blank.</param>
    procedure Configure(NewTransferFromCode: Code[10]; NewTransferToCode: Code[10]; NewInTransitCode: Code[10]; NewDirectTransfer: Boolean; NewExternalDocNo: Code[35])
    begin
        TransferFromCode := NewTransferFromCode;
        TransferToCode := NewTransferToCode;
        InTransitCode := NewInTransitCode;
        DirectTransfer := NewDirectTransfer;
        ExternalDocNo := NewExternalDocNo;
    end;

    /// <summary>Sets the dates of the order. A blank shipment or receipt date is calculated by Business Central.</summary>
    /// <param name="NewPostingDate">Posting date.</param>
    /// <param name="NewShipmentDate">Requested shipment date, or blank.</param>
    /// <param name="NewReceiptDate">Requested receipt date, or blank.</param>
    procedure ConfigureDates(NewPostingDate: Date; NewShipmentDate: Date; NewReceiptDate: Date)
    begin
        PostingDate := NewPostingDate;
        ShipmentDate := NewShipmentDate;
        ReceiptDate := NewReceiptDate;
    end;

    /// <summary>Sets the lines to create. The answer then lists them with a total.</summary>
    /// <param name="NewLines">The checked lines of the request.</param>
    procedure ConfigureLines(NewLines: JsonArray)
    begin
        Lines := NewLines;
        HasLines := true;
    end;

    /// <summary>Sets stagingId and output of the request. The lines come from the staged file when the request sends one.</summary>
    /// <param name="NewStagedInput">The checked staged input.</param>
    procedure ConfigureStaged(NewStagedInput: Codeunit "Transfer Create Staged ori")
    begin
        StagedInput := NewStagedInput;
    end;

    local procedure CreateOrder(var Argument: Record "Message Argument ori")
    var
        TransferHeader: Record "Transfer Header";
        ResponseJson: JsonObject;
    begin
        TransferHeader.Init();
        TransferHeader."No." := '';
        TransferHeader.Insert(true);

        TransferHeader.Validate("Transfer-from Code", TransferFromCode);
        TransferHeader.Validate("Transfer-to Code", TransferToCode);
        // The location validations take Direct Transfer and In-Transit Code from the transfer route (BC 29), so the request values are validated after them.
        // An order that is already non-direct is left alone: validating false again would refuse a receiving location with warehouse handling.
        if DirectTransfer or TransferHeader."Direct Transfer" then
            TransferHeader.Validate("Direct Transfer", DirectTransfer);
        if not DirectTransfer then
            TransferHeader.Validate("In-Transit Code", InTransitCode);
        TransferHeader.Validate("Posting Date", PostingDate);
        ValidateDates(TransferHeader, Argument);
        if ExternalDocNo <> '' then
            TransferHeader.Validate("External Document No.", ExternalDocNo);
        TransferHeader.Modify(true);

        if StagedInput.HasStagedInput() then
            StagedInput.InsertLines(TransferHeader, Argument)
        else
            if HasLines then
                InsertTransferLines(TransferHeader, Argument);

        TransferHeader.Find();

        BuildSuccessResponse(TransferHeader, ResponseJson);
        if HasLines or StagedInput.HasStagedInput() then
            AddTransferLinesToResponse(TransferHeader, ResponseJson);
        Argument.SetResponseJson(ResponseJson);
        Argument."Content Type" := Argument.GetContentTypeJson();
    end;

    /// <summary>
    /// Validates the requested dates. Business Central calculates the other date from each of them, so two dates are only
    /// kept when they fit in one of the two directions. A pair that does not fit is refused, and the error rolls the header back.
    /// </summary>
    local procedure ValidateDates(var TransferHeader: Record "Transfer Header"; var Argument: Record "Message Argument ori")
    var
        CalculatedReceiptDate: Date;
        RefusalText: Text;
        DatesDoNotFitErr: Label 'receiptDate %1 does not fit shipmentDate %2. Business Central calculates receipt date %3 from this shipment date, the shipping time, the warehouse handling times and the calendars.', Comment = '%1 = requested receipt date, %2 = requested shipment date, %3 = calculated receipt date; is-IS=receiptDate %1 passar ekki við shipmentDate %2. Business Central reiknar móttökudagsetninguna %3 út frá þessari afhendingardagsetningu, afhendingartíma, afgreiðslutíma í vöruhúsi og dagatölum.';
        DatesNextStepTxt: Label 'Send only one of the two dates, or send a pair that fits, for example this shipmentDate with receiptDate %1.', Comment = '%1 = calculated receipt date; is-IS=Sendu aðeins aðra dagsetninguna, eða tvær dagsetningar sem passa saman, til dæmis þetta shipmentDate með receiptDate %1.';
    begin
        if ShipmentDate <> 0D then
            TransferHeader.Validate("Shipment Date", ShipmentDate);
        if ReceiptDate = 0D then
            exit;
        CalculatedReceiptDate := TransferHeader."Receipt Date";
        if (ShipmentDate <> 0D) and (CalculatedReceiptDate = ReceiptDate) then
            exit;
        TransferHeader.Validate("Receipt Date", ReceiptDate);
        if (ShipmentDate = 0D) or (TransferHeader."Shipment Date" = ShipmentDate) then
            exit;

        RefusalText := StrSubstNo(DatesDoNotFitErr, Format(ReceiptDate, 0, 9), Format(ShipmentDate, 0, 9), Format(CalculatedReceiptDate, 0, 9));
        Argument.AddError("Bifrost Error Code ori"::InvalidParameter, RefusalText, 'receiptDate', Format(ReceiptDate, 0, 9), Format(CalculatedReceiptDate, 0, 9), StrSubstNo(DatesNextStepTxt, Format(CalculatedReceiptDate, 0, 9)));
        Argument.RaiseCollectedErrors("Bifrost Error Code ori"::InvalidParameter, RefusalText);
    end;

    local procedure InsertTransferLines(TransferHeader: Record "Transfer Header"; var Argument: Record "Message Argument ori")
    var
        TransferLine: Record "Transfer Line";
        RequestValueReader: Codeunit "Request Value Reader ori";
        LineToken: JsonToken;
        LineJson: JsonObject;
        LineIndex: Integer;
        NextLineNo: Integer;
    begin
        NextLineNo := 10000;
        for LineIndex := 1 to Lines.Count() do begin
            Lines.Get(LineIndex - 1, LineToken);
            LineJson := LineToken.AsObject();
            TransferLine.Init();
            TransferLine."Document No." := TransferHeader."No.";
            TransferLine."Line No." := NextLineNo;
            TransferLine.Insert(true);
            RequestValueReader.ValidateTransferLine(TransferLine, LineJson, LineIndex, Argument);
            TransferLine.Modify(true);
            NextLineNo += 10000;
        end;
    end;

    local procedure AddTransferLinesToResponse(TransferHeader: Record "Transfer Header"; var ResponseJson: JsonObject)
    var
        TransferLine: Record "Transfer Line";
        LinesArray: JsonArray;
        LineJson: JsonObject;
        TotalsJson: JsonObject;
        TotalQuantity: Decimal;
    begin
        TransferLine.SetRange("Document No.", TransferHeader."No.");
        if TransferLine.FindSet() then
            repeat
                Clear(LineJson);
                LineJson.Add('lineNo', TransferLine."Line No.");
                LineJson.Add('itemNo', TransferLine."Item No.");
                LineJson.Add('description', TransferLine.Description);
                LineJson.Add('quantity', TransferLine.Quantity);
                LineJson.Add('unitOfMeasureCode', TransferLine."Unit of Measure Code");
                LinesArray.Add(LineJson);
                TotalQuantity += TransferLine.Quantity;
            until TransferLine.Next() = 0;

        TotalsJson.Add('quantity', TotalQuantity);
        StagedInput.AddLinesToResponse(LinesArray, ResponseJson);
        ResponseJson.Add('totals', TotalsJson);
    end;

    local procedure BuildSuccessResponse(TransferHeader: Record "Transfer Header"; var ResponseJson: JsonObject)
    begin
        ResponseJson.Add('status', 'Success');
        ResponseJson.Add('documentNo', TransferHeader."No.");
        ResponseJson.Add('systemId', Format(TransferHeader.SystemId, 0, 4));
        ResponseJson.Add('transferFromCode', TransferHeader."Transfer-from Code");
        ResponseJson.Add('transferToCode', TransferHeader."Transfer-to Code");
        ResponseJson.Add('inTransitCode', TransferHeader."In-Transit Code");
        ResponseJson.Add('directTransfer', TransferHeader."Direct Transfer");
        ResponseJson.Add('postingDate', Format(TransferHeader."Posting Date", 0, 9));
        ResponseJson.Add('shipmentDate', Format(TransferHeader."Shipment Date", 0, 9));
        ResponseJson.Add('receiptDate', Format(TransferHeader."Receipt Date", 0, 9));
        ResponseJson.Add('externalDocumentNo', TransferHeader."External Document No.");
        ResponseJson.Add('statusAfter', StatusToText(TransferHeader.Status));
    end;

    local procedure StatusToText(StatusValue: Option Open,Released): Text
    begin
        case StatusValue of
            StatusValue::Open:
                exit('Open');
            StatusValue::Released:
                exit('Released');
        end;
        exit('');
    end;
}
