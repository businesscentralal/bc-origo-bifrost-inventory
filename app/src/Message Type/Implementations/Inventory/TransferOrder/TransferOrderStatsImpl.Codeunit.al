namespace Origo.Bifrost.Inventory;

using Microsoft.Inventory.Transfer;
using Origo.Bifrost;

codeunit 10076905 "Transfer Order Stats Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;

    procedure IsEnabled(): Boolean
    var
        DomainGate: Codeunit "Inventory Domain Gate ori";
    begin
        exit(DomainGate.IsEnabled("Inventory Domain ori"::TransferOrders, Database::"Transfer Header", false, false));
    end;

    procedure GetFilterTableNo() FilterTableId: Integer
    begin
        exit(Database::"Transfer Header");
    end;

    procedure GetDescription() Description: Text[250]
    var
        DescriptionLbl: Label 'Returns transfer order statistics: line quantity, parcels, net/gross weight and volume.', Comment = 'is-IS=Skilar tölfræði millifærslupöntunar: magni á línum, pökkum, nettó- og brúttóþyngd og rúmmáli. (þyngd millifærslu, pakkar, rúmmál millifærslu, magn millifærslu).';
    begin
        exit(DescriptionLbl);
    end;

    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'transfer statistics, transfer weight, parcels, transfer volume, transfer quantities', Comment = 'is-IS=tölfræði millifærslu, þyngd millifærslu, pakkar, rúmmál millifærslu, magn millifærslu';
    begin
        exit(KeywordsLbl);
    end;

    procedure GetSelectionDescription(): Text
    var
        SelectionDescriptionLbl: Label 'Reads transfer order quantities, parcels, weights and volume without changing the order; use PreviewPost for posting prediction.', Comment = 'is-IS=Les magn, pakka, þyngdir og rúmmál millifærslupöntunar án breytinga; notaðu PreviewPost til að spá fyrir um bókun.';
    begin
        exit(SelectionDescriptionLbl);
    end;

    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Envelope := Parts.GetEnvelope('Inventory.TransferOrder.Statistics');
        exit(true);
    end;

    procedure GetTarget(var Target: JsonArray): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Target := Parts.GetTarget('Inventory.TransferOrder.Statistics');
        exit(true);
    end;

    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Parameters := Parts.GetParameters('Inventory.TransferOrder.Statistics');
        exit(true);
    end;

    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Response := Parts.GetResponse('Inventory.TransferOrder.Statistics');
        exit(true);
    end;

    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Errors := Parts.GetErrors('Inventory.TransferOrder.Statistics');
        exit(true);
    end;

    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Effect := Parts.GetEffect('Inventory.TransferOrder.Statistics');
        exit(true);
    end;

    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    procedure GetRelated(var Related: JsonArray): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Related := Parts.GetRelated('Inventory.TransferOrder.Statistics');
        exit(true);
    end;

    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Workflow := Parts.GetWorkflow('Inventory.TransferOrder.Statistics');
        exit(Workflow.Keys().Count() > 0);
    end;

    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Examples := Parts.GetExamples('Inventory.TransferOrder.Statistics');
        exit(Examples.Count() > 0);
    end;

    procedure GetOverview(var Overview: Text): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Overview := Parts.GetOverview('Inventory.TransferOrder.Statistics');
        exit(Overview <> '');
    end;

    procedure GetNotes(var Notes: Text): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Notes := Parts.GetNotes('Inventory.TransferOrder.Statistics');
        exit(Notes <> '');
    end;

    procedure GetMessageDirection() MessageDirection: Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Inbound);
    end;

    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        TransferHeader: Record "Transfer Header";
        TransferLine: Record "Transfer Line";
        Parts: Codeunit "Inventory Contract Parts ori";
        DomainGate: Codeunit "Inventory Domain Gate ori";
        DocumentLookup: Codeunit "Document Lookup ori";
        ResponseJson: JsonObject;
        TotalsJson: JsonObject;
        LineQty: Decimal;
        TotalParcels: Decimal;
        TotalNetWeight: Decimal;
        TotalGrossWeight: Decimal;
        TotalVolume: Decimal;
        LineCount: Integer;
        AllowedKeysTok: Label 'documentNo, transferOrderNo, systemId, recordSystemId, id', Locked = true;
        NoKeyTok: Label 'no', Locked = true;
    begin
        if not DomainGate.AssertEnabled(Argument, "Inventory Domain ori"::TransferOrders, Database::"Transfer Header", false, false) then
            exit;
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        if not Parts.CheckUnknownKeys(Argument, AllowedKeysTok + ', ' + NoKeyTok) then
            exit;
        if not DocumentLookup.FindTransferHeader(Argument, TransferHeader) then
            exit;
        TransferLine.SetRange("Document No.", TransferHeader."No.");
        TransferLine.SetRange("Derived From Line No.", 0);
        if TransferLine.FindSet() then
            repeat
                LineCount += 1;
                LineQty += TransferLine.Quantity;
                TotalNetWeight += TransferLine.Quantity * TransferLine."Net Weight";
                TotalGrossWeight += TransferLine.Quantity * TransferLine."Gross Weight";
                TotalVolume += TransferLine.Quantity * TransferLine."Unit Volume";
                if TransferLine."Units per Parcel" > 0 then
                    TotalParcels += Round(TransferLine.Quantity / TransferLine."Units per Parcel", 1, '>');
            until TransferLine.Next() = 0;
        TotalsJson.Add('lineCount', LineCount);
        TotalsJson.Add('quantity', LineQty);
        TotalsJson.Add('parcels', TotalParcels);
        TotalsJson.Add('netWeight', TotalNetWeight);
        TotalsJson.Add('grossWeight', TotalGrossWeight);
        TotalsJson.Add('volume', TotalVolume);
        ResponseJson.Add('status', 'Success');
        ResponseJson.Add('documentNo', TransferHeader."No.");
        ResponseJson.Add('transferFromCode', TransferHeader."Transfer-from Code");
        ResponseJson.Add('transferToCode', TransferHeader."Transfer-to Code");
        ResponseJson.Add('directTransfer', TransferHeader."Direct Transfer");
        ResponseJson.Add('statusValue', StatusToText(TransferHeader.Status));
        ResponseJson.Add('postingDate', Format(TransferHeader."Posting Date", 0, 9));
        ResponseJson.Add('shipmentDate', Format(TransferHeader."Shipment Date", 0, 9));
        ResponseJson.Add('receiptDate', Format(TransferHeader."Receipt Date", 0, 9));
        ResponseJson.Add('totals', TotalsJson);
        Argument.SetResponseJson(ResponseJson);
        Argument."Content Type" := Argument.GetContentTypeJson();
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
