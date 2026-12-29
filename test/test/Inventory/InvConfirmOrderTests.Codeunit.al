namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Assembly.Document;
using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Inventory.Costing;
using Microsoft.Inventory.Counting.Document;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Setup;
using Microsoft.Inventory.Transfer;
using Microsoft.Purchases.Document;
using Microsoft.Purchases.History;
using Microsoft.Sales.Document;
using Microsoft.Sales.History;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;

/// <summary>Issue 286: document validation runs before the irreversible confirmation gate.</summary>
codeunit 97903 "Inv. Confirm Order Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Helper: Codeunit "Transfer Order Test Helper";
        LibraryInventory: Codeunit "Library - Inventory";

    [Test]
    procedure UndoShipment_UnknownDocument_BothCounts_1033()
    begin
        VerifyUnknownUndo(1033);
    end;

    [Test]
    procedure UndoShipment_UnknownDocument_BothCounts_1039()
    begin
        VerifyUnknownUndo(1039);
    end;

    [Test]
    procedure Ship_NoLines_NotConfirmation_1033()
    begin
        VerifyShipNoLines(1033, 'no lines');
    end;

    [Test]
    procedure Ship_NoLines_NotConfirmation_1039()
    begin
        VerifyShipNoLines(1039, 'engar línur');
    end;

    [Test]
    procedure Ship_ValidOrder_ConfirmsThenPosts_1033()
    begin
        VerifyValidShip(1033);
    end;

    [Test]
    procedure Ship_ValidOrder_ConfirmsThenPosts_1039()
    begin
        VerifyValidShip(1039);
    end;

    [Test]
    procedure OtherGatedTypes_InvalidDocument_NotConfirmation_1033()
    begin
        VerifyOtherTypes(1033);
    end;

    [Test]
    procedure OtherGatedTypes_InvalidDocument_NotConfirmation_1039()
    begin
        VerifyOtherTypes(1039);
    end;

    [Test]
    procedure CostRuns_ValidFilter_StillConfirms_1033()
    begin
        VerifyCostStillConfirms(1033);
    end;

    [Test]
    procedure CostRuns_ValidFilter_StillConfirms_1039()
    begin
        VerifyCostStillConfirms(1039);
    end;

    [Test]
    procedure JournalBatch_NamedInFull_1033()
    begin
        VerifyPhysJournalName(1033);
    end;

    [Test]
    procedure JournalBatch_NamedInFull_1039()
    begin
        VerifyPhysJournalName(1039);
    end;

    [Test]
    procedure OtherJournals_NamedInFull_1033()
    begin
        VerifyOtherJournalNames(1033);
    end;

    [Test]
    procedure OtherJournals_NamedInFull_1039()
    begin
        VerifyOtherJournalNames(1039);
    end;

    [Test]
    procedure DocumentNames_1033()
    begin
        VerifyDocumentNames(1033);
    end;

    [Test]
    procedure DocumentNames_1039()
    begin
        VerifyDocumentNames(1039);
    end;

    [Test]
    procedure AdjustCostText_1033()
    begin
        VerifyAdjustCostText(1033);
    end;

    [Test]
    procedure AdjustCostText_1039()
    begin
        VerifyAdjustCostText(1039);
    end;

    [Test]
    procedure CostToGLText_1033()
    begin
        VerifyCostToGLText(1033);
    end;

    [Test]
    procedure CostToGLText_1039()
    begin
        VerifyCostToGLText(1039);
    end;

    [Test]
    procedure CostToGLFilters_Refused_1033()
    begin
        VerifyCostToGLFilterRefusals(1033);
    end;

    [Test]
    procedure CostToGLFilters_Refused_1039()
    begin
        VerifyCostToGLFilterRefusals(1039);
    end;

    [Test]
    [HandlerFunctions('PostingMessage')]
    procedure CostToGLWarnings_1033()
    begin
        VerifyUnusedJournalWarnings(1033);
    end;

    [Test]
    [HandlerFunctions('PostingMessage')]
    procedure CostToGLWarnings_1039()
    begin
        VerifyUnusedJournalWarnings(1039);
    end;

    /// <summary>Issue 394: an assembly posting with a quantity of 0 is refused, not put up for confirmation.</summary>
    [Test]
    [HandlerFunctions('PostingMessage')]
    procedure Scenario_AC10_ConfirmZero_IsRefused()
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
        Header: Record "Assembly Header";
        AssemblyHelper: Codeunit "Assembly Order Test Helper";
        FoundationSetup: RecordRef;
        Request: JsonObject;
        Response: JsonObject;
        Changed: Boolean;
        Previous: Boolean;
    begin
        // [GIVEN] Confirmation is required, and an order that can be posted
        Changed := EnableRequiredConfirmation(FoundationSetup, Previous);
        AssemblyHelper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        AssemblyHelper.CreateAssemblyOrder(Header, ParentItem."No.", 4);
        Request.Add('documentNo', Header."No.");
        Response := Dispatch("Message Type ori"::"Inventory.AssemblyOrder.Post", Request, 1033);
        AssertCode(Response, 'ConfirmationRequired');
        // [WHEN] The call sends 0
        Request.Add('quantityToAssemble', 0);
        Response := Dispatch("Message Type ori"::"Inventory.AssemblyOrder.Post", Request, 1033);
        // [THEN] The quantity is refused instead
        AssertCode(Response, 'InvalidParameter');
        AssertText(Response, 'parameter', 'quantityToAssemble');
        AssertText(Response, 'received', '0');
        RestoreConfirmation(FoundationSetup, Changed, Previous);
    end;

    [MessageHandler]
    procedure PostingMessage(Message: Text[1024])
    begin
    end;

    local procedure VerifyPhysJournalName(LanguageId: Integer)
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        FoundationSetup: RecordRef;
        Request: JsonObject;
        Lines: JsonArray;
        Name: Text;
        Changed: Boolean;
        Previous: Boolean;
    begin
        // Story #339 AC1, AC4: the batch is named the same way however it is selected.
        CreateStockItem(Item);
        CreateNamedBatch(Batch, "Item Journal Template Type"::"Phys. Inventory");
        LibraryInventory.CreateItemJournalLine(Line, Batch."Journal Template Name", Batch.Name, Line."Entry Type"::"Positive Adjmt.", Item."No.", 2);
        Line."Phys. Inventory" := true;
        Line.Modify();
        Name := Batch."Journal Template Name" + '|' + Batch.Name;
        Changed := EnableRequiredConfirmation(FoundationSetup, Previous);

        Request.Add('journalTemplateName', LowerCase(Batch."Journal Template Name"));
        Request.Add('journalBatchName', LowerCase(Batch.Name));
        AssertNamed("Message Type ori"::"Inventory.PhysInventory.Post", '', Request, LanguageId, RecordText(Name, LanguageId));

        Clear(Request);
        AssertNamed("Message Type ori"::"Inventory.PhysInventory.Post", CopyStr(Name, 1, 250), Request, LanguageId, RecordText(Name, LanguageId));

        Clear(Request);
        AssertNamed("Message Type ori"::"Inventory.PhysInventory.Post", CopyStr(Format(Batch.SystemId, 0, 4), 1, 250), Request, LanguageId, RecordText(Name, LanguageId));

        Clear(Request);
        Lines.Add(Format(Line.SystemId, 0, 4));
        Request.Add('lineSystemIds', Lines);
        AssertNamed("Message Type ori"::"Inventory.PhysInventory.Post", CopyStr(Name, 1, 250), Request, LanguageId, RecordText(Name, LanguageId));
        Assert.IsTrue(Line.Get(Line."Journal Template Name", Line."Journal Batch Name", Line."Line No."), 'Nothing is posted without the right count.');
        RestoreConfirmation(FoundationSetup, Changed, Previous);
    end;

    local procedure VerifyOtherJournalNames(LanguageId: Integer)
    var
        Item: Record Item;
        Location: Record Location;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        CalculateValue: Report "Calculate Inventory Value";
        LibraryWarehouse: Codeunit "Library - Warehouse";
        FoundationSetup: RecordRef;
        Request: JsonObject;
        Changed: Boolean;
        Previous: Boolean;
    begin
        // Story #339 AC5: the reclassification and revaluation batches are named in full.
        CreateStockItem(Item);
        CreateNamedBatch(Batch, "Item Journal Template Type"::Transfer);
        LibraryWarehouse.CreateLocationWithInventoryPostingSetup(Location);
        LibraryInventory.CreateItemJournalLine(Line, Batch."Journal Template Name", Batch.Name, Line."Entry Type"::Transfer, Item."No.", 2);
        Line.Validate("New Location Code", Location.Code);
        Line.Modify(true);
        Changed := EnableRequiredConfirmation(FoundationSetup, Previous);
        Request.Add('journalTemplateName', Batch."Journal Template Name");
        Request.Add('journalBatchName', Batch.Name);
        AssertNamed("Message Type ori"::"Inventory.Reclassification.Post", '', Request, LanguageId,
            RecordText(Batch."Journal Template Name" + '|' + Batch.Name, LanguageId));

        CreateNamedBatch(Batch, "Item Journal Template Type"::Revaluation);
        Clear(Line);
        Line."Journal Template Name" := Batch."Journal Template Name";
        Line."Journal Batch Name" := Batch.Name;
        Item.SetRange("No.", Item."No.");
        CalculateValue.SetItemJnlLine(Line);
        CalculateValue.SetParameters(WorkDate(), 'CONFIRM-339', false, "Inventory Value Calc. Per"::"Item Ledger Entry", false, false, false, "Inventory Value Calc. Base"::" ", false);
        CalculateValue.SetTableView(Item);
        CalculateValue.UseRequestPage(false);
        CalculateValue.Run();
        Clear(Request);
        Request.Add('templateName', Batch."Journal Template Name");
        Request.Add('batchName', Batch.Name);
        AssertNamed("Message Type ori"::"Inventory.Revaluation.Post", '', Request, LanguageId,
            RecordText(Batch."Journal Template Name" + '|' + Batch.Name, LanguageId));
        RestoreConfirmation(FoundationSetup, Changed, Previous);
    end;

    local procedure VerifyDocumentNames(LanguageId: Integer)
    var
        Item: Record Item;
        OrderHeader: Record "Phys. Invt. Order Header";
        OrderLine: Record "Phys. Invt. Order Line";
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        PurchaseHeader: Record "Purchase Header";
        PurchaseLine: Record "Purchase Line";
        Shipment: Record "Sales Shipment Header";
        Receipt: Record "Purch. Rcpt. Header";
        LibrarySales: Codeunit "Library - Sales";
        LibraryPurchase: Codeunit "Library - Purchase";
        FoundationSetup: RecordRef;
        Request: JsonObject;
        OrderNo: Code[20];
        Changed: Boolean;
        Previous: Boolean;
    begin
        // Story #339 AC5: a document sent in data only is named by its number.
        OrderHeader."No." := CopyStr(DelChr(Format(CreateGuid(), 0, 4), '=', '-'), 1, MaxStrLen(OrderHeader."No."));
        OrderHeader.Status := OrderHeader.Status::Finished;
        OrderHeader.Insert();
        OrderLine."Document No." := OrderHeader."No.";
        OrderLine."Line No." := 10000;
        OrderLine.Insert();

        CreateStockItem(Item);
        LibrarySales.CreateSalesHeader(SalesHeader, SalesHeader."Document Type"::Order, '');
        LibrarySales.CreateSalesLine(SalesLine, SalesHeader, SalesLine.Type::Item, Item."No.", 2);
        OrderNo := SalesHeader."No.";
        LibrarySales.PostSalesDocument(SalesHeader, true, false);
        Shipment.SetRange("Order No.", OrderNo);
        Shipment.FindFirst();

        LibraryPurchase.CreatePurchHeader(PurchaseHeader, PurchaseHeader."Document Type"::Order, '');
        LibraryPurchase.CreatePurchaseLine(PurchaseLine, PurchaseHeader, PurchaseLine.Type::Item, Item."No.", 2);
        OrderNo := PurchaseHeader."No.";
        LibraryPurchase.PostPurchaseDocument(PurchaseHeader, true, false);
        Receipt.SetRange("Order No.", OrderNo);
        Receipt.FindFirst();

        Changed := EnableRequiredConfirmation(FoundationSetup, Previous);
        Request.Add('documentNo', OrderHeader."No.");
        AssertNamed("Message Type ori"::"Inventory.PhysInventoryOrder.Post", '', Request, LanguageId, RecordText(OrderHeader."No.", LanguageId));
        Clear(Request);
        Request.Add('documentNo', Shipment."No.");
        Request.Add('lineNos', FirstLine());
        AssertNamed("Message Type ori"::"Sales.Shipment.Undo", '', Request, LanguageId, RecordText(Shipment."No.", LanguageId));
        Clear(Request);
        Request.Add('documentNo', Receipt."No.");
        Request.Add('lineNos', FirstLine());
        AssertNamed("Message Type ori"::"Purchase.Receipt.Undo", '', Request, LanguageId, RecordText(Receipt."No.", LanguageId));
        RestoreConfirmation(FoundationSetup, Changed, Previous);
    end;

    local procedure VerifyAdjustCostText(LanguageId: Integer)
    var
        Item: Record Item;
        AllItems: Record Item;
        Category: Record "Item Category";
        FoundationSetup: RecordRef;
        Request: JsonObject;
        Response: JsonObject;
        Expected: Text;
        LongFilter: Text;
        Changed: Boolean;
        Previous: Boolean;
    begin
        // Story #339 AC2, AC4: items are counted, the applied filter is named and the subject is not shown.
        LibraryInventory.CreateItem(Item);
        Category.Code := CopyStr(DelChr(Format(CreateGuid(), 0, 4), '=', '-'), 1, MaxStrLen(Category.Code));
        Category.Insert();
        Item."Item Category Code" := Category.Code;
        Item.Modify();
        Changed := EnableRequiredConfirmation(FoundationSetup, Previous);

        Request.Add('itemNoFilter', Item."No.");
        if LanguageId = 1033 then
            Expected := '(cost adjustment, items: 1, itemNoFilter ' + Item."No." + ', postToGL false)'
        else
            Expected := '(kostnaðarleiðrétting, vörur: 1, itemNoFilter ' + Item."No." + ', postToGL false)';
        AssertNamed("Message Type ori"::"Inventory.AdjustCost.Run", 'XCONF339-SUBJECT', Request, LanguageId, Expected);

        Clear(Request);
        Request.Add('itemCategoryFilter', Category.Code);
        Request.Add('postToGL', true);
        if LanguageId = 1033 then
            Expected := '(cost adjustment, items: 1, itemCategoryFilter ' + Category.Code + ', postToGL true)'
        else
            Expected := '(kostnaðarleiðrétting, vörur: 1, itemCategoryFilter ' + Category.Code + ', postToGL true)';
        AssertNamed("Message Type ori"::"Inventory.AdjustCost.Run", '', Request, LanguageId, Expected);

        Clear(Request);
        Request.Add('itemNoFilter', 'XNOMATCH339');
        if LanguageId = 1033 then
            Expected := '(cost adjustment, items: 0, itemNoFilter XNOMATCH339, postToGL false)'
        else
            Expected := '(kostnaðarleiðrétting, vörur: 0, itemNoFilter XNOMATCH339, postToGL false)';
        AssertNamed("Message Type ori"::"Inventory.AdjustCost.Run", '', Request, LanguageId, Expected);

        Clear(Request);
        Request.Add('itemNoFilter', '');
        if LanguageId = 1033 then
            Expected := '(cost adjustment, all items: ' + Format(AllItems.Count(), 0, 9) + ', postToGL false)'
        else
            Expected := '(kostnaðarleiðrétting, allar vörur: ' + Format(AllItems.Count()) + ', postToGL false)';
        AssertNamed("Message Type ori"::"Inventory.AdjustCost.Run", '', Request, LanguageId, Expected);

        Clear(Request);
        LongFilter := PadStr('', 251, 'X');
        Request.Add('itemNoFilter', LongFilter);
        Response := Dispatch("Message Type ori"::"Inventory.AdjustCost.Run", Request, LanguageId);
        AssertCode(Response, 'InvalidParameter');
        AssertText(Response, 'parameter', 'itemNoFilter');
        RestoreConfirmation(FoundationSetup, Changed, Previous);
    end;

    local procedure VerifyCostToGLText(LanguageId: Integer)
    var
        Pending: Record "Post Value Entry to G/L";
        FoundationSetup: RecordRef;
        Request: JsonObject;
        Expected: Text;
        PendingCount: Integer;
        ItemNo: Code[20];
        Changed: Boolean;
        Previous: Boolean;
    begin
        // Story #339 AC2, AC4: pending entries are counted and each sent filter is named.
        ItemNo := CopyStr(DelChr(Format(CreateGuid(), 0, 4), '=', '-'), 1, MaxStrLen(ItemNo));
        CreatePendingEntry(ItemNo);
        CreatePendingEntry(ItemNo);
        PendingCount := Pending.Count();
        Changed := EnableRequiredConfirmation(FoundationSetup, Previous);

        Request.Add('itemNoFilter', ItemNo);
        Request.Add('postingDateFilter', Format(WorkDate(), 0, 9));
        if LanguageId = 1033 then
            Expected := '(G/L posting, pending value entries: 2, itemNoFilter ' + ItemNo + ', postingDateFilter ' + Format(WorkDate(), 0, 9) + ')'
        else
            Expected := '(fjárhagsbókun, óbókaðar virðisfærslur: 2, itemNoFilter ' + ItemNo + ', postingDateFilter ' + Format(WorkDate(), 0, 9) + ')';
        AssertNamed("Message Type ori"::"Inventory.CostToGL.Post", 'XCONF339-SUBJECT', Request, LanguageId, Expected);

        Clear(Request);
        Request.Add('itemNoFilter', 'XNOMATCH339');
        if LanguageId = 1033 then
            Expected := '(G/L posting, pending value entries: 0, itemNoFilter XNOMATCH339)'
        else
            Expected := '(fjárhagsbókun, óbókaðar virðisfærslur: 0, itemNoFilter XNOMATCH339)';
        AssertNamed("Message Type ori"::"Inventory.CostToGL.Post", '', Request, LanguageId, Expected);

        Clear(Request);
        if LanguageId = 1033 then
            Expected := '(G/L posting, all pending value entries: ' + Format(PendingCount) + ')'
        else
            Expected := '(fjárhagsbókun, allar óbókaðar virðisfærslur: ' + Format(PendingCount) + ')';
        AssertNamed("Message Type ori"::"Inventory.CostToGL.Post", '', Request, LanguageId, Expected);
        Assert.AreEqual(PendingCount, Pending.Count(), 'Nothing is posted without the right count.');
        RestoreConfirmation(FoundationSetup, Changed, Previous);
    end;

    local procedure VerifyCostToGLFilterRefusals(LanguageId: Integer)
    var
        Pending: Record "Post Value Entry to G/L";
        FoundationSetup: RecordRef;
        Request: JsonObject;
        Response: JsonObject;
        List: JsonArray;
        PendingCount: Integer;
        Changed: Boolean;
        Previous: Boolean;
    begin
        // Story #339 clarification 7: an unusable filter never selects everything, with or without the setting.
        CreatePendingEntry('XCONF339-GL');
        PendingCount := Pending.Count();
        List.Add('1896-S');
        Request.Add('itemNoFilter', List);
        Response := Dispatch("Message Type ori"::"Inventory.CostToGL.Post", Request, LanguageId);
        AssertCode(Response, 'InvalidParameterFormat');
        AssertText(Response, 'parameter', 'itemNoFilter');
        Changed := EnableRequiredConfirmation(FoundationSetup, Previous);
        Response := Dispatch("Message Type ori"::"Inventory.CostToGL.Post", Request, LanguageId);
        AssertCode(Response, 'InvalidParameterFormat');

        Clear(Request);
        Request.Add('postingDateFilter', 'abc..');
        Response := Dispatch("Message Type ori"::"Inventory.CostToGL.Post", Request, LanguageId);
        AssertCode(Response, 'InvalidParameter');
        AssertText(Response, 'parameter', 'postingDateFilter');
        Assert.IsTrue(Response.Contains('expected'), 'The refusal says what is expected.');
        Assert.IsTrue(Response.Contains('nextStep'), 'The refusal says what to do.');

        Clear(Request);
        Request.Add('postingDateFilter', 20260101);
        Response := Dispatch("Message Type ori"::"Inventory.CostToGL.Post", Request, LanguageId);
        AssertCode(Response, 'InvalidParameterFormat');
        Assert.AreEqual(PendingCount, Pending.Count(), 'A refused filter posts nothing.');
        RestoreConfirmation(FoundationSetup, Changed, Previous);
    end;

    local procedure VerifyUnusedJournalWarnings(LanguageId: Integer)
    var
        Item: Record Item;
        InventorySetup: Record "Inventory Setup";
        LedgerSetup: Record "General Ledger Setup";
        Pending: Record "Post Value Entry to G/L";
        FoundationSetup: RecordRef;
        Request: JsonObject;
        Response: JsonObject;
        Warnings: JsonToken;
        Warning: JsonToken;
        Value: JsonToken;
        WasMandatory: Boolean;
        WasAutomaticCostPosting: Boolean;
        ExpectedMessage: Text;
        Changed: Boolean;
        Previous: Boolean;
    begin
        // Story #339 AC3: names that are not used are reported and the posting still runs.
        LedgerSetup.Get();
        WasMandatory := LedgerSetup."Journal Templ. Name Mandatory";
        LedgerSetup."Journal Templ. Name Mandatory" := false;
        LedgerSetup.Modify();
        InventorySetup.Get();
        WasAutomaticCostPosting := InventorySetup."Automatic Cost Posting";
        InventorySetup."Automatic Cost Posting" := false;
        InventorySetup.Modify();
        CreateStockItem(Item);
        InventorySetup.Get();
        InventorySetup."Automatic Cost Posting" := WasAutomaticCostPosting;
        InventorySetup.Modify();
        Pending.SetRange("Item No.", Item."No.");
        Assert.IsFalse(Pending.IsEmpty(), 'The stock posting leaves an entry pending for G/L.');
        Changed := EnableRequiredConfirmation(FoundationSetup, Previous);

        Request.Add('itemNoFilter', Item."No.");
        Request.Add('journalTemplateName', 'NOPE-LONGER-THAN-TEN');
        Request.Add('journalBatchName', 'X');
        Request.Add('expectedCount', 1);
        Response := Dispatch("Message Type ori"::"Inventory.CostToGL.Post", Request, LanguageId);
        AssertText(Response, 'status', 'Success');
        AssertText(Response, 'posted', 'true');
        Assert.IsTrue(Pending.IsEmpty(), 'The call posts the owned pending cost despite the unused journal names.');
        Assert.IsTrue(Response.Get('warnings', Warnings), 'Unused names are reported.');
        Assert.AreEqual(2, Warnings.AsArray().Count(), 'One warning per unused name.');
        Warnings.AsArray().Get(0, Warning);
        if LanguageId = 1033 then
            ExpectedMessage := 'journalTemplateName NOPE-LONGER-THAN-TEN was not used, because General Ledger Setup does not require a journal template.'
        else
            ExpectedMessage := 'journalTemplateName NOPE-LONGER-THAN-TEN var ekki notað, þar sem fjárhagsgrunnur krefst ekki bókarsniðmáts.';
        AssertText(Warning.AsObject(), 'code', 'InvalidParameter');
        AssertText(Warning.AsObject(), 'parameter', 'journalTemplateName');
        AssertText(Warning.AsObject(), 'message', ExpectedMessage);
        Assert.IsTrue(Warning.AsObject().Get('nextStep', Value), 'The warning says what to do.');

        // No names, or empty names, give no warnings field.
        Clear(Request);
        Request.Add('itemNoFilter', Item."No.");
        Request.Add('journalTemplateName', '');
        Request.Add('expectedCount', 1);
        Response := Dispatch("Message Type ori"::"Inventory.CostToGL.Post", Request, LanguageId);
        AssertText(Response, 'status', 'Success');
        Assert.IsFalse(Response.Contains('warnings'), 'Nothing to warn about.');

        // A setup that requires a template keeps the native check and adds no warning.
        LedgerSetup."Journal Templ. Name Mandatory" := true;
        LedgerSetup.Modify();
        CreatePendingEntry(Item."No.");
        Request.Replace('journalTemplateName', 'NOPE');
        Request.Add('journalBatchName', 'X');
        Response := Dispatch("Message Type ori"::"Inventory.CostToGL.Post", Request, LanguageId);
        AssertCode(Response, 'BusinessCentralError');
        Assert.IsFalse(Response.Contains('warnings'), 'No warning when the names are used.');

        LedgerSetup.Get();
        LedgerSetup."Journal Templ. Name Mandatory" := WasMandatory;
        LedgerSetup.Modify();
        RestoreConfirmation(FoundationSetup, Changed, Previous);
    end;

    local procedure AssertNamed(MessageType: Enum "Message Type ori"; Subject: Text[250]; Request: JsonObject; LanguageId: Integer; ExpectedText: Text)
    var
        Response: JsonObject;
        Token: JsonToken;
        Payload: Text;
    begin
        // A wrong count shows the text and runs nothing.
        Request.Add('expectedCount', 2);
        Response := DispatchWithSubject(MessageType, Subject, Request, LanguageId);
        Response.WriteTo(Payload);
        AssertCode(Response, 'ConfirmationMismatch');
        AssertText(Response, 'expected', '1');
        Response.Get('error', Token);
        Assert.IsTrue(Token.AsValue().AsText().Contains(ExpectedText), 'Expected ' + ExpectedText + ' in ' + Payload);
        Assert.IsFalse(Token.AsValue().AsText().Contains('SUBJECT'), 'An unread subject is not shown: ' + Payload);
    end;

    local procedure FirstLine() Lines: JsonArray
    begin
        Lines.Add(10000);
    end;

    local procedure RecordText(Name: Text; LanguageId: Integer): Text
    begin
        if LanguageId = 1033 then
            exit('(record ' + Name + ')');
        exit('(færsla ' + Name + ')');
    end;

    local procedure CreateStockItem(var Item: Record Item)
    var
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
    begin
        LibraryInventory.CreateItem(Item);
        CreateNamedBatch(Batch, "Item Journal Template Type"::Item);
        LibraryInventory.CreateItemJournalLine(Line, Batch."Journal Template Name", Batch.Name, Line."Entry Type"::"Positive Adjmt.", Item."No.", 10);
        Line.Validate("Posting Date", WorkDate());
        Line.Validate("Unit Amount", 12);
        Line.Modify(true);
        LibraryInventory.PostItemJournalLine(Batch."Journal Template Name", Batch.Name);
    end;

    local procedure CreateNamedBatch(var Batch: Record "Item Journal Batch"; JournalType: Enum "Item Journal Template Type")
    var
        JournalTemplate: Record "Item Journal Template";
    begin
        Clear(Batch);
        LibraryInventory.CreateItemJournalTemplateByType(JournalTemplate, JournalType);
        LibraryInventory.CreateItemJournalBatch(Batch, JournalTemplate.Name);
    end;

    local procedure CreatePendingEntry(ItemNo: Code[20])
    var
        Pending: Record "Post Value Entry to G/L";
        ValueEntry: Record "Value Entry";
        NextNo: Integer;
    begin
        NextNo := ValueEntry.GetLastEntryNo();
        if Pending.FindLast() then
            if Pending."Value Entry No." > NextNo then
                NextNo := Pending."Value Entry No.";
        Pending.Init();
        Pending."Value Entry No." := NextNo + 1000;
        Pending."Item No." := ItemNo;
        Pending."Posting Date" := WorkDate();
        Pending.Insert();
    end;

    local procedure VerifyUnknownUndo(LanguageId: Integer)
    var
        FoundationSetup: RecordRef;
        Request: JsonObject;
        Response: JsonObject;
        Changed: Boolean;
        Previous: Boolean;
    begin
        Changed := EnableRequiredConfirmation(FoundationSetup, Previous);
        Clear(Request);
        Request.Add('documentNo', 'X-MISSING-286');
        Response := Dispatch("Message Type ori"::"Inventory.Transfer.UndoShipment", Request, LanguageId);
        AssertCode(Response, 'RecordNotFound');
        Request.Add('expectedCount', 1);
        Response := Dispatch("Message Type ori"::"Inventory.Transfer.UndoShipment", Request, LanguageId);
        AssertCode(Response, 'RecordNotFound');
        Request.Replace('expectedCount', 2);
        Response := Dispatch("Message Type ori"::"Inventory.Transfer.UndoShipment", Request, LanguageId);
        AssertCode(Response, 'RecordNotFound');
        RestoreConfirmation(FoundationSetup, Changed, Previous);
    end;

    local procedure VerifyShipNoLines(LanguageId: Integer; ExpectedText: Text)
    var
        Header: Record "Transfer Header";
        FoundationSetup: RecordRef;
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        Payload: Text;
        Changed: Boolean;
        Previous: Boolean;
    begin
        Changed := EnableRequiredConfirmation(FoundationSetup, Previous);
        CreateHeaderOnly(Header);
        Request.Add('documentNo', Header."No.");
        Response := Dispatch("Message Type ori"::"Inventory.TransferOrder.Ship", Request, LanguageId);
        AssertCode(Response, 'PreconditionFailed');
        Response.WriteTo(Payload);
        Assert.IsTrue(Response.Get('error', Token), Payload);
        Assert.IsTrue(StrPos(Token.AsValue().AsText(), ExpectedText) > 0, Payload);
        Request.Add('expectedCount', 2);
        Response := Dispatch("Message Type ori"::"Inventory.TransferOrder.Ship", Request, LanguageId);
        AssertCode(Response, 'PreconditionFailed');
        Assert.IsFalse(Response.Get('code', Token) and (Token.AsValue().AsText() = 'ConfirmationMismatch'), 'A count is not compared for an order with no lines.');
        if Header.Get(Header."No.") then
            Header.Delete(true);
        RestoreConfirmation(FoundationSetup, Changed, Previous);
    end;

    local procedure VerifyValidShip(LanguageId: Integer)
    var
        Header: Record "Transfer Header";
        FoundationSetup: RecordRef;
        Request: JsonObject;
        Lines: JsonArray;
        Line: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        Changed: Boolean;
        Previous: Boolean;
    begin
        Changed := EnableRequiredConfirmation(FoundationSetup, Previous);
        CreateOrder(Header);
        Line.Add('lineNo', 10000);
        Line.Add('qtyToShip', 1);
        Lines.Add(Line);
        Request.Add('documentNo', Header."No.");
        Request.Add('lines', Lines);
        Response := Dispatch("Message Type ori"::"Inventory.TransferOrder.Ship", Request, LanguageId);
        AssertCode(Response, 'ConfirmationRequired');
        AssertText(Response, 'expected', '1');
        Request.Add('expectedCount', 2);
        Response := Dispatch("Message Type ori"::"Inventory.TransferOrder.Ship", Request, LanguageId);
        AssertCode(Response, 'ConfirmationMismatch');
        Request.Replace('expectedCount', 1);
        Response := Dispatch("Message Type ori"::"Inventory.TransferOrder.Ship", Request, LanguageId);
        Assert.IsTrue(Response.Get('status', Token), 'Ship response has a status.');
        Assert.AreEqual('Success', Token.AsValue().AsText(), 'A matching count ships the order.');
        RestoreConfirmation(FoundationSetup, Changed, Previous);
    end;

    local procedure VerifyOtherTypes(LanguageId: Integer)
    var
        FoundationSetup: RecordRef;
        Request: JsonObject;
        LineNos: JsonArray;
        Response: JsonObject;
        Changed: Boolean;
        Previous: Boolean;
    begin
        Changed := EnableRequiredConfirmation(FoundationSetup, Previous);
        Clear(Request);
        Request.Add('documentNo', 'X-MISSING-286');
        Response := Dispatch("Message Type ori"::"Inventory.TransferOrder.Receive", Request, LanguageId);
        AssertNotConfirmation(Response);
        Clear(Request);
        Request.Add('documentNo', 'X-MISSING-286');
        Request.Add('postingType', 'Ship');
        Response := Dispatch("Message Type ori"::"Inventory.TransferOrder.Post", Request, LanguageId);
        AssertNotConfirmation(Response);
        Clear(Request);
        Request.Add('documentNo', 'X-MISSING-286');
        Response := Dispatch("Message Type ori"::"Inventory.AssemblyOrder.Post", Request, LanguageId);
        AssertNotConfirmation(Response);
        Response := Dispatch("Message Type ori"::"Inventory.Assembly.UndoPost", Request, LanguageId);
        AssertNotConfirmation(Response);
        Clear(Request);
        Response := Dispatch("Message Type ori"::"Inventory.Reclassification.Post", Request, LanguageId);
        AssertNotConfirmation(Response);
        Response := DispatchWithSubject("Message Type ori"::"Inventory.PhysInventory.Post", 'XCONFIRM-BOUNDARY', Request, LanguageId);
        AssertNotConfirmation(Response);
        Response := DispatchWithSubject("Message Type ori"::"Inventory.Revaluation.Post", 'XCONFIRM-BOUNDARY', Request, LanguageId);
        AssertNotConfirmation(Response);
        Response := DispatchWithSubject("Message Type ori"::"Inventory.PhysInventoryOrder.Post", 'X-MISSING-286', Request, LanguageId);
        AssertNotConfirmation(Response);
        Clear(Request);
        Request.Add('documentNo', 'X-MISSING-286');
        LineNos.Add(10000);
        Request.Add('lineNos', LineNos);
        Response := Dispatch("Message Type ori"::"Sales.Shipment.Undo", Request, LanguageId);
        AssertNotConfirmation(Response);
        Response := Dispatch("Message Type ori"::"Purchase.Receipt.Undo", Request, LanguageId);
        AssertNotConfirmation(Response);
        Clear(Request);
        Request.Add('postingDate', '2026-01-01');
        Response := Dispatch("Message Type ori"::"Inventory.AdjustCost.Run", Request, LanguageId);
        AssertCode(Response, 'UnknownParameter');
        RestoreConfirmation(FoundationSetup, Changed, Previous);
    end;

    local procedure VerifyCostStillConfirms(LanguageId: Integer)
    var
        FoundationSetup: RecordRef;
        Request: JsonObject;
        Response: JsonObject;
        Changed: Boolean;
        Previous: Boolean;
    begin
        Changed := EnableRequiredConfirmation(FoundationSetup, Previous);
        Request.Add('itemNoFilter', 'XCONFIRM-BOUNDARY');
        Response := Dispatch("Message Type ori"::"Inventory.AdjustCost.Run", Request, LanguageId);
        AssertCode(Response, 'ConfirmationRequired');
        AssertText(Response, 'expected', '1');
        Clear(Request);
        Request.Add('itemNoFilter', 'XCONFIRM-BOUNDARY');
        Response := Dispatch("Message Type ori"::"Inventory.CostToGL.Post", Request, LanguageId);
        AssertCode(Response, 'ConfirmationRequired');
        AssertText(Response, 'expected', '1');
        RestoreConfirmation(FoundationSetup, Changed, Previous);
    end;

    local procedure CreateHeaderOnly(var Header: Record "Transfer Header")
    var
        FromLocation: Record Location;
        ToLocation: Record Location;
        TransitLocation: Record Location;
        Item: Record Item;
        Setup: Record "Inventory Setup ori";
    begin
        Setup.InsertIfNotExists();
        Setup."Transfer Orders" := true;
        Setup.Modify(true);
        Helper.SetupLocationsAndItem(FromLocation, ToLocation, TransitLocation, Item, 0);
        Helper.CreateTransferHeader(Header, FromLocation.Code, ToLocation.Code, TransitLocation.Code);
    end;

    local procedure CreateOrder(var Header: Record "Transfer Header")
    var
        FromLocation: Record Location;
        ToLocation: Record Location;
        TransitLocation: Record Location;
        Item: Record Item;
        Setup: Record "Inventory Setup ori";
    begin
        Setup.InsertIfNotExists();
        Setup."Transfer Orders" := true;
        Setup.Modify(true);
        Helper.SetupLocationsAndItem(FromLocation, ToLocation, TransitLocation, Item, 0);
        FromLocation.Rename(CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '-'), 1, 10));
        ToLocation.Rename(CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '-'), 1, 10));
        TransitLocation.Rename(CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '-'), 1, 10));
        Item.Rename(CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '-'), 1, 20));
        Helper.CreatePositiveAdjustment(Item."No.", FromLocation.Code, 10);
        Helper.CreateTransferHeader(Header, FromLocation.Code, ToLocation.Code, TransitLocation.Code);
        Helper.CreateTransferLine(Header, Item."No.", 4);
    end;

    local procedure Dispatch(MessageType: Enum "Message Type ori"; Request: JsonObject; LanguageId: Integer) Response: JsonObject
    begin
        Response := DispatchWithSubject(MessageType, '', Request, LanguageId);
    end;

    local procedure DispatchWithSubject(MessageType: Enum "Message Type ori"; Subject: Text[250]; Request: JsonObject; LanguageId: Integer) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ContentType: Text[100];
        Payload: Text;
        MessageId: Guid;
        EmptyTaskId: Guid;
        ResponseTime: Duration;
    begin
        Request.WriteTo(Payload);
        RequestContent.AddText(Payload);
        Dispatcher.EnqueueAndProcess(MessageType, "Message Version ori"::"1.0", Subject, '', 'application/json', RequestContent,
            EmptyTaskId, LanguageId, MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(Payload, 1);
        Assert.IsTrue(Response.ReadFrom(Payload), 'Dispatcher returns JSON.');
    end;

    local procedure AssertCode(Response: JsonObject; Expected: Text)
    var
        Token: JsonToken;
        Payload: Text;
    begin
        Response.WriteTo(Payload);
        Assert.IsTrue(Response.Get('code', Token), Payload);
        Assert.AreEqual(Expected, Token.AsValue().AsText(), Payload);
    end;

    local procedure AssertText(Response: JsonObject; Name: Text; Expected: Text)
    var
        Token: JsonToken;
        Payload: Text;
    begin
        Response.WriteTo(Payload);
        Assert.IsTrue(Response.Get(Name, Token), Payload);
        Assert.AreEqual(Expected, Token.AsValue().AsText(), Payload);
    end;

    local procedure AssertNotConfirmation(Response: JsonObject)
    var
        Token: JsonToken;
        Payload: Text;
    begin
        Response.WriteTo(Payload);
        Assert.IsTrue(Response.Get('code', Token), Payload);
        Assert.AreNotEqual('ConfirmationRequired', Token.AsValue().AsText(), Payload);
        Assert.AreNotEqual('ConfirmationMismatch', Token.AsValue().AsText(), Payload);
    end;

    local procedure EnableRequiredConfirmation(var FoundationSetup: RecordRef; var PreviousConfirmation: Boolean): Boolean
    var
        ConfirmationField: FieldRef;
        FieldIndex: Integer;
    begin
        FoundationSetup.Open(Database::"Setup ori");
        if not FoundationSetup.FindFirst() then
            exit(false);
        for FieldIndex := 1 to FoundationSetup.FieldCount() do begin
            ConfirmationField := FoundationSetup.FieldIndex(FieldIndex);
            if ConfirmationField.Name() = 'Require Irreversible Confirm' then begin
                PreviousConfirmation := ConfirmationField.Value();
                ConfirmationField.Value := true;
                FoundationSetup.Modify();
                exit(true);
            end;
        end;
        FoundationSetup.Close();
        exit(false);
    end;

    local procedure RestoreConfirmation(var FoundationSetup: RecordRef; ChangedConfirmation: Boolean; PreviousConfirmation: Boolean)
    var
        ConfirmationField: FieldRef;
        FieldIndex: Integer;
    begin
        if not ChangedConfirmation then
            exit;
        FoundationSetup.FindFirst();
        for FieldIndex := 1 to FoundationSetup.FieldCount() do begin
            ConfirmationField := FoundationSetup.FieldIndex(FieldIndex);
            if ConfirmationField.Name() = 'Require Irreversible Confirm' then begin
                ConfirmationField.Value := PreviousConfirmation;
                FoundationSetup.Modify();
                FoundationSetup.Close();
                exit;
            end;
        end;
    end;
}
