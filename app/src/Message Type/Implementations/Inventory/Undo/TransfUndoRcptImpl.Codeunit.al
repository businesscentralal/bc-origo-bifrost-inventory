namespace Origo.Bifrost.Inventory;

using Microsoft.Inventory.Transfer;
using Origo.Bifrost;

codeunit 10076911 "Transf Undo Rcpt Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;

    procedure IsEnabled(): Boolean
    begin
        // Preserve the released enum and interface ABI, but do not advertise an operation the platform cannot execute.
        exit(false);
    end;

    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::"Transfer Receipt Header");
    end;

    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Unavailable compatibility identifier; posted transfer receipt undo is not supported.', Comment = 'is-IS=Óvirkt samhæfnisauðkenni; afturköllun bókaðrar flutningsmóttöku er ekki studd. (afturkalla millifærslumóttöku).';
    begin
        exit(DescriptionLbl);
    end;

    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'undo transfer receipt', Comment = 'is-IS=afturkalla millifærslumóttöku';
    begin
        exit(KeywordsLbl);
    end;

    procedure GetSelectionDescription(): Text
    var
        SelectionDescriptionLbl: Label 'Unavailable operation. Use a new transfer order to return received goods.', Comment = 'is-IS=Aðgerð ekki í boði. Notaðu nýja flutningspöntun til að skila mótteknum vörum.';
    begin
        exit(SelectionDescriptionLbl);
    end;

    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        Subject: JsonObject;
    begin
        Subject.Add('use', 'notUsed');
        Subject.Add('description', 'The posted transfer receipt is named under data.documentNo; subject is not read.');
        Envelope.Add('subject', Subject);
        Envelope.Add('dataRequired', true);
        Envelope.Add('version', '1.0');
        Envelope.Add('contentType', 'text/json');
        exit(true);
    end;

    procedure GetTarget(var Target: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Target.Add(ContractMgt.TargetEntry('data.documentNo', 'document no.', 'The No. of the Transfer Receipt Header. It is looked up only to tell a missing receipt from one that exists but cannot be undone.'));
        exit(true);
    end;

    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Parameters.Add(ContractMgt.Parameter('documentNo', 'string', true, 'No. of the posted transfer receipt, at most 20 characters; a longer value is cut to 20.'));
        exit(true);
    end;

    procedure GetResponse(var Response: JsonObject): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        Fields.Add(ContractMgt.ResponseField('status', 'string', 'This type never answers Success: a call that passes the checks is answered with the error status and the text that receipt undo is not available.'));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'The Transfer Orders domain is turned off for this company.', 'Turn the domain on from the Inventory Setup page, then send the call again.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'The caller does not hold the Inv. Posting Gate permission set.', 'Assign Inv. Posting Gate. Note that the type refuses every receipt anyway.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, 'documentNo must be specified.', 'documentNo is absent, null or blank.', 'Send the number of the posted transfer receipt as text in documentNo. A posted receipt cannot be undone: return the goods with a new transfer order (Inventory.TransferOrder.Create).'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'documentNo is an array, an object or a Boolean.', 'Send the number of the posted transfer receipt as text in documentNo. A posted receipt cannot be undone: return the goods with a new transfer order (Inventory.TransferOrder.Create).'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'Posted transfer receipt %1 was not found.', 'No Transfer Receipt Header has that number.', 'Check the number with Data.Records.Get on table Transfer Receipt Header. A posted receipt cannot be undone: return the goods with a new transfer order (Inventory.TransferOrder.Create).'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'Posted transfer receipts cannot be undone in this Business Central version.', 'The posted transfer receipt exists. Every such call is refused.', 'Do not call this type for a correction. Undo the shipment with Inventory.Transfer.UndoShipment, or correct the stock with a new posting.'));
        exit(true);
    end;

    procedure GetEffect(var Effect: JsonObject): Boolean
    begin
        Effect.Add('effect', 'read');
        Effect.Add('writes', false);
        Effect.Add('posts', false);
        Effect.Add('changes', 'Nothing. The call only looks up the posted transfer receipt and then always answers an error, because receipt undo is not available in this Business Central version.');
        Effect.Add('idempotent', true);
        Effect.Add('permissionSet', 'BIFROST Full ori');
        exit(true);
    end;

    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    procedure GetRelated(var Related: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Related.Add(ContractMgt.RelatedEntry('Inventory.Transfer.UndoShipment', 'Undo a posted transfer shipment. Receipt undo is not available in this version.'));
        Related.Add(ContractMgt.RelatedEntry('Inventory.TransferOrder.Post', 'Post the transfer order when the receipt was posted wrongly and a new posting is the way to correct it.'));
        exit(true);
    end;

    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Steps: JsonArray;
    begin
        Clear(Workflow);
        Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.Create', 'Move the goods back with a new transfer order from the receiving location to the sending one.'));
        Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.Post', 'Ship and receive the new transfer order.'));
        Workflow.Add('steps', Steps);
        exit(true);
    end;

    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Examples.Add(ContractMgt.Example('Ask to undo posted transfer receipt 109001 (always refused)', '{"type":"Inventory.Transfer.UndoReceipt","data":{"documentNo":"109001"}}', '{"status":"Error","code":"PreconditionFailed","error":"Posted transfer receipts cannot be undone in this Business Central version."}'));
        exit(true);
    end;

    procedure GetOverview(var Overview: Text): Boolean
    var
        OverviewLbl: Label 'Refuses to undo a posted transfer receipt in this Business Central version. A receipt that exists is answered with an error, and nothing is changed.', Comment = 'is-IS=Hafnar afturköllun bókaðrar millifærslumóttöku í þessari útgáfu Business Central. Móttöku sem er til er svarað með villu og engu er breytt.';
    begin
        Overview := OverviewLbl;
        exit(true);
    end;

    procedure GetNotes(var Notes: Text): Boolean
    var
        NotesLbl: Label 'Disabled in the active message roster; the released identifier is retained for compatibility only. Success is never returned: a posted transfer receipt that exists is answered with an error, and one that does not exist is answered with a not found error. The codes are PreconditionFailed and RecordNotFound, respectively. Nothing is changed, so nothing is committed and the call can be repeated. The caller needs the Transfer Orders domain turned on in Inventory Setup and the Inv. Posting Gate permission set, although nothing is posted. Use Inventory.Transfer.UndoShipment to undo a posted transfer shipment. The type does not read subject.', Comment = 'is-IS=Óvirkt í virka skilaboðalistanum; útgefið auðkenni er haldið eingöngu vegna samhæfni. Success er aldrei skilað: bókaðri millifærslumóttöku sem er til er svarað með villu og þeirri sem er ekki til er svarað með villu um að hún finnist ekki. Kóðarnir eru PreconditionFailed og RecordNotFound. Móttökur sem eru til skila PreconditionFailed. Engu er breytt, svo ekkert er staðfest og kallið má endurtaka. Kallandinn þarf að hafa flutningspöntunarsviðið kveikt í Inventory Setup og heimildasafnið Bókunarhlið birgða, þótt ekkert sé bókað. Notaðu Inventory.Transfer.UndoShipment til að afturkalla bókaða millifærsluafhendingu. Tegundin les ekki subject.';
    begin
        Notes := NotesLbl;
        exit(true);
    end;

    procedure GetMessageDirection() MessageDirection: Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Inbound);
    end;

    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        ReceiptHeader: Record "Transfer Receipt Header";
        DomainGate: Codeunit "Inventory Domain Gate ori";
        Parts: Codeunit "Inventory Contract Parts ori";
        RequestJson: JsonObject;
        DocumentNo: Code[20];
        SendReceiptNoLbl: Label 'Send the number of the posted transfer receipt as text in documentNo. A posted receipt cannot be undone: return the goods with a new transfer order (Inventory.TransferOrder.Create).', Comment = 'is-IS=Sendu númer bókuðu millifærslumóttökunnar sem texta í documentNo. Ekki er hægt að afturkalla bókaða móttöku: skilaðu vörunum með nýrri millifærslupöntun (Inventory.TransferOrder.Create).';
        CheckReceiptNoLbl: Label 'Check the number with Data.Records.Get on table Transfer Receipt Header. A posted receipt cannot be undone: return the goods with a new transfer order (Inventory.TransferOrder.Create).', Comment = 'is-IS=Athugaðu númerið með Data.Records.Get á töflunni Transfer Receipt Header. Ekki er hægt að afturkalla bókaða móttöku: skilaðu vörunum með nýrri millifærslupöntun (Inventory.TransferOrder.Create).';
        ReceiptExpectedTok: Label 'the number of a posted transfer receipt', Comment = 'is-IS=númer bókaðrar millifærslumóttöku';
        ReceivedNo: Text;
        MissingDocErr: Label 'documentNo must be specified.', Comment = 'is-IS=documentNo verður að vera tilgreint.';
        NotFoundErr: Label 'Posted transfer receipt %1 was not found.', Comment = '%1 = document no., is-IS=Bókuð millifærslumóttaka %1 fannst ekki.';
        UnsupportedTxt: Label 'Transfer receipt undo is unavailable.', Comment = 'is-IS=Afturköllun flutningsmóttöku er ekki í boði.';
        ReturnGoodsTxt: Label 'Create a new transfer order to return the received goods.', Comment = 'is-IS=Stofnaðu nýja flutningspöntun til að skila mótteknum vörum.';
        NotSupportedErr: Label 'Posted transfer receipts cannot be undone in this Business Central version.', Comment = 'is-IS=Ekki er hægt að afturkalla bókaðar millifærslumóttökur í þessari útgáfu Business Central.';
    begin
        if not DomainGate.AssertEnabled(Argument, "Inventory Domain ori"::TransferOrders, Database::"Transfer Receipt Header", false, true) then
            exit;
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        RequestJson := Argument.GetRequestJson();
        if not Parts.TryReadDocumentNo(Argument, RequestJson, 'documentNo', MissingDocErr, ReceiptExpectedTok, SendReceiptNoLbl, ReceivedNo) then
            exit;
        DocumentNo := CopyStr(DelChr(ReceivedNo, '<>', ' '), 1, MaxStrLen(DocumentNo));
        if not ReceiptHeader.Get(DocumentNo) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(NotFoundErr, DocumentNo), 'documentNo', ReceivedNo, ReceiptExpectedTok, CheckReceiptNoLbl);
            exit;
        end;
        Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, NotSupportedErr, 'documentNo', DocumentNo, UnsupportedTxt, ReturnGoodsTxt);
    end;
}
