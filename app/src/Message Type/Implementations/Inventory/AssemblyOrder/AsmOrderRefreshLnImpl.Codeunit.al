namespace Origo.Bifrost.Inventory;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.Item;
using Origo.Bifrost;

codeunit 10076850 "Asm. Order RefreshLn Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;

    procedure IsEnabled(): Boolean
    var
        DomainGate: Codeunit "Inventory Domain Gate ori";
    begin
        exit(DomainGate.IsEnabled("Inventory Domain ori"::Assembly, Database::"Assembly Header", true, false));
    end;

    procedure GetFilterTableNo() FilterTableId: Integer
    begin
        exit(Database::"Assembly Header");
    end;

    procedure GetDescription() Description: Text[250]
    var
        DescriptionLbl: Label 'Refreshes assembly order component lines from the parent item''s BOM (RefreshBOM).', Comment = 'is-IS=Endurnýjar íhlutalínur samsetningarpöntunar úr uppskrift móðurvörunnar (RefreshBOM). (uppfæra samsetningarlínur, uppfæra íhluti úr uppskrift, endurhlaða íhlutalista, endurreikna íhluti).';
    begin
        exit(DescriptionLbl);
    end;

    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'refresh assembly lines, update components from bom, reload bill of materials, recalculate components', Comment = 'is-IS=uppfæra samsetningarlínur, uppfæra íhluti úr uppskrift, endurhlaða íhlutalista, endurreikna íhluti';
    begin
        exit(KeywordsLbl);
    end;

    procedure GetSelectionDescription(): Text
    var
        SelectionDescriptionLbl: Label 'Refreshes assembly components from the parent item BOM; use Create to create a new assembly order.', Comment = 'is-IS=Uppfærir samsetningarhluti úr uppskrift móðurvöru; notaðu Create til að búa til nýja samsetningarpöntun.';
    begin
        exit(SelectionDescriptionLbl);
    end;

    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Envelope := Parts.GetEnvelope('Inventory.AssemblyOrder.RefreshLines');
        exit(true);
    end;

    procedure GetTarget(var Target: JsonArray): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Target := Parts.GetTarget('Inventory.AssemblyOrder.RefreshLines');
        exit(true);
    end;

    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Parameters := Parts.GetParameters('Inventory.AssemblyOrder.RefreshLines');
        exit(true);
    end;

    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Response := Parts.GetResponse('Inventory.AssemblyOrder.RefreshLines');
        exit(true);
    end;

    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Errors := Parts.GetErrors('Inventory.AssemblyOrder.RefreshLines');
        exit(true);
    end;

    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Effect := Parts.GetEffect('Inventory.AssemblyOrder.RefreshLines');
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
        Related := Parts.GetRelated('Inventory.AssemblyOrder.RefreshLines');
        exit(true);
    end;

    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Workflow := Parts.GetWorkflow('Inventory.AssemblyOrder.RefreshLines');
        exit(Workflow.Keys().Count() > 0);
    end;

    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Examples := Parts.GetExamples('Inventory.AssemblyOrder.RefreshLines');
        exit(Examples.Count() > 0);
    end;

    procedure GetOverview(var Overview: Text): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Overview := Parts.GetOverview('Inventory.AssemblyOrder.RefreshLines');
        exit(Overview <> '');
    end;

    procedure GetNotes(var Notes: Text): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Notes := Parts.GetNotes('Inventory.AssemblyOrder.RefreshLines');
        exit(Notes <> '');
    end;

    procedure GetMessageDirection() MessageDirection: Enum "Msg Direction ori"
    begin
        exit(enum::"Msg Direction ori"::Inbound);
    end;

    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        AssemblyHeader: Record "Assembly Header";
        AssemblyLine: Record "Assembly Line";
        AssemblyLineManagement: Codeunit "Assembly Line Management";
        DueDateWarning: Codeunit "Asm. Due Date Warning ori";
        DomainGate: Codeunit "Inventory Domain Gate ori";
        DocumentLookup: Codeunit "Document Lookup ori";
        ResponseJson: JsonObject;
        LinesBefore: Integer;
        LinesAfter: Integer;
    begin
        if not DomainGate.AssertEnabled(Argument, "Inventory Domain ori"::Assembly, Database::"Assembly Header", true, false) then
            exit;
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();

        if not DocumentLookup.FindAssemblyHeader(Argument, AssemblyHeader) then
            exit;

        AssemblyLine.SetRange("Document Type", AssemblyHeader."Document Type");
        AssemblyLine.SetRange("Document No.", AssemblyHeader."No.");
        LinesBefore := AssemblyLine.Count();

        if not CheckCanRefresh(Argument, AssemblyHeader) then
            exit;
        // Rebuild the lines only. Validating "Item No." again would reset the description, unit, bin, dates, dimensions and quantity to assemble.
        BindSubscription(DueDateWarning);
        AssemblyLineManagement.UpdateAssemblyLines(AssemblyHeader, AssemblyHeader, AssemblyHeader.FieldNo("Item No."), true, 0, AssemblyHeader.FieldNo("Item No."));
        UnbindSubscription(DueDateWarning);

        LinesAfter := AssemblyLine.Count();
        AssemblyHeader.Get(AssemblyHeader."Document Type", AssemblyHeader."No.");

        ResponseJson.Add('status', 'Success');
        ResponseJson.Add('documentNo', AssemblyHeader."No.");
        ResponseJson.Add('itemNo', AssemblyHeader."Item No.");
        ResponseJson.Add('quantity', AssemblyHeader.Quantity);
        ResponseJson.Add('linesBefore', LinesBefore);
        ResponseJson.Add('linesAfter', LinesAfter);
        DueDateWarning.AddWarnings(ResponseJson);
        Argument.SetResponseJson(ResponseJson);
        Argument."Content Type" := Argument.GetContentTypeJson();
    end;

    local procedure CheckCanRefresh(var Argument: Record "Message Argument ori"; AssemblyHeader: Record "Assembly Header"): Boolean
    var
        ParentItem: Record Item;
        NotOpenErr: Label 'Assembly order %1 is released, so its lines cannot be refreshed.', Comment = '%1 = document no.; is-IS=Samsetningarpöntun %1 er útgefin og því er ekki hægt að endurnýja línur hennar.';
        NotOpenExpectedLbl: Label 'An open assembly order.', Comment = 'is-IS=Opin samsetningarpöntun.';
        NotOpenNextStepLbl: Label 'Reopen the order with Inventory.AssemblyOrder.Reopen, then send the call again.', Comment = 'is-IS=Opnaðu pöntunina aftur með Inventory.AssemblyOrder.Reopen og sendu kallið svo aftur.';
    begin
        AssemblyHeader.CheckIsNotAsmToOrder();
        if AssemblyHeader.Status <> AssemblyHeader.Status::Open then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NotOpenErr, AssemblyHeader."No."), 'documentNo', AssemblyHeader."No.", NotOpenExpectedLbl, NotOpenNextStepLbl);
            exit(false);
        end;
        if ParentItem.Get(AssemblyHeader."Item No.") then
            ParentItem.TestField(Blocked, false);
        exit(true);
    end;
}
