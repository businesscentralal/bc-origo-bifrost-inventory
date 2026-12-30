namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Assembly.Document;
using Microsoft.Assembly.History;
using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Foundation.NoSeries;
using Microsoft.Inventory.Costing;
using Microsoft.Inventory.Counting.Journal;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Setup;
using Microsoft.Inventory.Transfer;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;

/// <summary>Issue 377: a posting preview uses no number of the posted document number series.</summary>
codeunit 97936 "Preview Number Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        AssemblyHelper: Codeunit "Assembly Order Test Helper";
        TransferHelper: Codeunit "Transfer Order Test Helper";
        InventoryLibrary: Codeunit "Inventory Test Library ori";
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryWarehouse: Codeunit "Library - Warehouse";

    /// <summary>Two previews and then a posting: the posted assembly order gets the first number of a Sequence series.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Assembly_PreviewTwiceThenPost_Sequence()
    begin
        VerifyAssembly("No. Series Implementation"::Sequence, 1033, false);
    end;

    /// <summary>The same with a Normal series.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Assembly_PreviewTwiceThenPost_Normal()
    begin
        VerifyAssembly("No. Series Implementation"::Normal, 1033, false);
    end;

    /// <summary>The same in Icelandic, for a released order.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Assembly_ReleasedOrder_Sequence_Icelandic()
    begin
        VerifyAssembly("No. Series Implementation"::Sequence, 1039, true);
    end;

    /// <summary>postingDate and quantityToAssemble are applied inside the preview; no number is used and the order keeps its values.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Assembly_PreviewWithAdjustments_Sequence()
    var
        Header: Record "Assembly Header";
        Request: JsonObject;
        Before: Text;
        FirstNo: Code[20];
    begin
        // [GIVEN] An order for 4 with a Sequence series
        CreateAssembly(Header, "No. Series Implementation"::Sequence, 100, FirstNo);
        Before := AssemblySnapshot(Header);
        // [WHEN] The preview asks for 1 piece on another date
        Request.Add('quantityToAssemble', 1);
        Request.Add('postingDate', Format(CalcDate('<+1D>', WorkDate()), 0, 9));
        PreviewAssembly(Header, Request);
        PreviewAssembly(Header, Request);
        // [THEN] The order is unchanged and the posting gets the first number
        Assert.AreEqual(Before, AssemblySnapshot(Header), 'The preview leaves the order unchanged.');
        PostAssembly(Header, FirstNo);
    end;

    /// <summary>A posting number that is already stored on the order survives the preview and is used by the posting.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Assembly_StoredPostingNo_IsKept()
    var
        Header: Record "Assembly Header";
        Request: JsonObject;
        StoredNo: Code[20];
        FirstNo: Code[20];
    begin
        // [GIVEN] An order that already has a posting number
        CreateAssembly(Header, "No. Series Implementation"::Sequence, 100, FirstNo);
        StoredNo := CopyStr('X' + FirstNo, 1, MaxStrLen(StoredNo));
        Header."Posting No." := StoredNo;
        Header.Modify(false);
        // [WHEN] The order is previewed
        PreviewAssembly(Header, Request);
        // [THEN] The stored number is still there and the posting uses it
        Header.Get(Header."Document Type", Header."No.");
        Assert.AreEqual(StoredNo, Header."Posting No.", 'The stored posting number is kept.');
        PostAssembly(Header, StoredNo);
    end;

    /// <summary>A preview that Business Central refuses uses no number either.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Assembly_RefusedPreview_UsesNoNumber()
    var
        Header: Record "Assembly Header";
        Line: Record "Assembly Line";
        Request: JsonObject;
        Response: JsonObject;
        FirstNo: Code[20];
    begin
        // [GIVEN] An order without component stock
        CreateAssembly(Header, "No. Series Implementation"::Sequence, 0, FirstNo);
        // [WHEN] The order is previewed
        Request.Add('documentNo', Header."No.");
        AssemblyHelper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.PreviewPost", Request, Response);
        // [THEN] The preview is refused, and after stock arrives the posting gets the first number
        Assert.AreEqual('Error', Response.GetText('status'), 'The preview is refused without stock.');
        Line.SetRange("Document Type", Header."Document Type");
        Line.SetRange("Document No.", Header."No.");
        Line.FindFirst();
        AssemblyHelper.CreatePositiveAdjustment(Line."No.", 100);
        PostAssembly(Header, FirstNo);
    end;

    /// <summary>A caller with the shipped Bifrost sets, not SUPER, previews and posts without a gap.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Assembly_RestrictedCaller_Sequence()
    var
        Header: Record "Assembly Header";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Request: JsonObject;
        FirstNo: Code[20];
    begin
        LowerPermissions.SetOutsideO365Scope();
        CreateAssembly(Header, "No. Series Implementation"::Sequence, 100, FirstNo);
        LowerCaller(LowerPermissions);
        PreviewAssembly(Header, Request);
        PostAssembly(Header, FirstNo);
        LowerPermissions.SetOutsideO365Scope();
    end;

    /// <summary>Shipment and receipt: previews before each posting use no number of a Sequence series.</summary>
    [Test]
    procedure Transfer_ShipAndReceive_Sequence()
    begin
        VerifyTransfer("No. Series Implementation"::Sequence, 1033);
    end;

    /// <summary>The same with Normal series.</summary>
    [Test]
    procedure Transfer_ShipAndReceive_Normal()
    begin
        VerifyTransfer("No. Series Implementation"::Normal, 1033);
    end;

    /// <summary>The same in Icelandic.</summary>
    [Test]
    procedure Transfer_ShipAndReceive_Sequence_Icelandic()
    begin
        VerifyTransfer("No. Series Implementation"::Sequence, 1039);
    end;

    /// <summary>A shipment preview that Business Central refuses uses no number.</summary>
    [Test]
    procedure Transfer_RefusedPreview_UsesNoNumber()
    var
        Header: Record "Transfer Header";
        OriginalSetup: Record "Inventory Setup";
        Request: JsonObject;
        Response: JsonObject;
        ShipmentNo: Code[20];
        ReceiptNo: Code[20];
    begin
        // [GIVEN] A released order without stock at the source
        CreateTransfer(Header, 0);
        SetTransferSeries("No. Series Implementation"::Sequence, OriginalSetup, ShipmentNo, ReceiptNo);
        // [WHEN] The shipment is previewed
        Request.Add('postingType', 'Ship');
        TransferHelper.ProcessMessage("Message Type ori"::"Inventory.TransferOrder.PreviewPost", Header."No.", Request, Response);
        // [THEN] It is refused, and after stock arrives the posting gets the first number
        Assert.AreEqual('Error', Response.GetText('status'), 'The preview is refused without stock.');
        TransferHelper.CreatePositiveAdjustment(FirstTransferItem(Header), Header."Transfer-from Code", 10);
        PostTransfer(Header, 'Ship');
        Assert.AreEqual(ShipmentNo, PostedShipmentNo(Header."No."), 'The refused preview used no number.');
        RestoreTransferSeries(OriginalSetup);
    end;

    /// <summary>A caller with the shipped Bifrost sets, not SUPER, previews and ships without a gap.</summary>
    [Test]
    procedure Transfer_RestrictedCaller_Sequence()
    var
        Header: Record "Transfer Header";
        OriginalSetup: Record "Inventory Setup";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        ShipmentNo: Code[20];
        ReceiptNo: Code[20];
    begin
        LowerPermissions.SetOutsideO365Scope();
        CreateTransfer(Header, 100);
        SetTransferSeries("No. Series Implementation"::Sequence, OriginalSetup, ShipmentNo, ReceiptNo);
        LowerCaller(LowerPermissions);
        PreviewTransfer(Header, 'Ship', 'postedShipmentNo');
        PostTransfer(Header, 'Ship');
        LowerPermissions.SetOutsideO365Scope();
        Assert.AreEqual(ShipmentNo, PostedShipmentNo(Header."No."), 'The preview used no number.');
        RestoreTransferSeries(OriginalSetup);
    end;

    /// <summary>A direct transfer that is posted as shipment and receipt uses no number of either series.</summary>
    [Test]
    procedure DirectTransfer_ShipmentAndReceipt_Sequence()
    var
        Header: Record "Transfer Header";
        DirectSetup: Record "Inventory Setup";
        OriginalSetup: Record "Inventory Setup";
        ShipmentNo: Code[20];
        ReceiptNo: Code[20];
        OrderNo: Code[20];
    begin
        // [GIVEN] A direct transfer that is posted as two documents
        InventoryLibrary.EnableTransferOrders();
        TransferHelper.SetDirectTransferPosting(false, DirectSetup);
        TransferHelper.CreateReleasedDirectTransfer(Header, 10);
        SetTransferSeries("No. Series Implementation"::Sequence, OriginalSetup, ShipmentNo, ReceiptNo);
        OrderNo := Header."No.";
        // [WHEN] It is previewed twice and then posted
        PreviewTransfer(Header, '', 'postedDirectTransferNo');
        PreviewTransfer(Header, '', 'postedDirectTransferNo');
        PostTransfer(Header, '');
        // [THEN] Both documents have the first number
        Assert.AreEqual(ShipmentNo, PostedShipmentNo(OrderNo), 'Shipment number.');
        Assert.AreEqual(ReceiptNo, PostedReceiptNo(OrderNo), 'Receipt number.');
        RestoreTransferSeries(OriginalSetup);
        TransferHelper.RestoreDirectTransferPosting(DirectSetup);
    end;

    /// <summary>A direct transfer posted as one document: a Normal series gives the number back.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure DirectTransfer_OneDocument_Normal_NoGap()
    begin
        VerifyDirectDocument("No. Series Implementation"::Normal, 0);
    end;

    /// <summary>A direct transfer posted as one document: each preview uses one number of a Sequence series, as the help says.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure DirectTransfer_OneDocument_Sequence_UsesNumberAsHelpSays()
    begin
        VerifyDirectDocument("No. Series Implementation"::Sequence, 2);
        VerifyTransferHelp(1033);
        VerifyTransferHelp(1039);
    end;

    /// <summary>The reclassification preview uses no number of a Sequence posting number series.</summary>
    [Test]
    procedure Reclassification_PreviewTwiceThenPost_Sequence()
    var
        Item: Record Item;
        Location: Record Location;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        SeriesCode: Code[20];
        FirstNo: Code[20];
    begin
        // [GIVEN] A transfer journal line with a posting number series
        CreateStock(Item);
        SeriesCode := CreateSeries("No. Series Implementation"::Sequence, FirstNo);
        CreateBatch(Batch, "Item Journal Template Type"::Transfer);
        LibraryWarehouse.CreateLocationWMS(Location, false, false, false, false, false);
        LibraryInventory.CreateItemJournalLine(Line, Batch."Journal Template Name", Batch.Name, Line."Entry Type"::Transfer, Item."No.", 2);
        Line.Validate("New Location Code", Location.Code);
        Line."Posting No. Series" := SeriesCode;
        Line.Modify(true);
        // [WHEN] [THEN] Two previews and a posting
        VerifyJournal("Message Type ori"::"Inventory.Reclassification.PreviewPost", "Message Type ori"::"Inventory.Reclassification.Post", Batch, Item."No.", FirstNo);
    end;

    /// <summary>The physical inventory preview uses no number of a Sequence posting number series.</summary>
    [Test]
    procedure PhysInventory_PreviewTwiceThenPost_Sequence()
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        CalculateInventory: Report "Calculate Inventory";
        SeriesCode: Code[20];
        FirstNo: Code[20];
    begin
        // [GIVEN] A counted line with a posting number series
        CreateStock(Item);
        SeriesCode := CreateSeries("No. Series Implementation"::Sequence, FirstNo);
        CreateBatch(Batch, "Item Journal Template Type"::"Phys. Inventory");
        Line."Journal Template Name" := Batch."Journal Template Name";
        Line."Journal Batch Name" := Batch.Name;
        Item.SetRange("No.", Item."No.");
        CalculateInventory.SetItemJnlLine(Line);
        CalculateInventory.InitializeRequest(WorkDate(), 'X377-COUNT', false, false);
        CalculateInventory.SetTableView(Item);
        CalculateInventory.UseRequestPage(false);
        CalculateInventory.RunModal();
        FindLine(Batch, Line);
        Line.Validate("Qty. (Phys. Inventory)", 8);
        Line."Posting No. Series" := SeriesCode;
        Line.Modify(true);
        // [WHEN] [THEN] Two previews and a posting
        VerifyJournal("Message Type ori"::"Inventory.PhysInventory.PreviewPost", "Message Type ori"::"Inventory.PhysInventory.Post", Batch, Item."No.", FirstNo);
    end;

    /// <summary>The revaluation preview uses no number of a Sequence posting number series.</summary>
    [Test]
    procedure Revaluation_PreviewTwiceThenPost_Sequence()
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        CalculateValue: Report "Calculate Inventory Value";
        FirstNo: Code[20];
    begin
        // [GIVEN] A revaluation batch with a posting number series
        CreateStock(Item);
        CreateBatch(Batch, "Item Journal Template Type"::Revaluation);
        Batch."Posting No. Series" := CreateSeries("No. Series Implementation"::Sequence, FirstNo);
        Batch.Modify(false);
        Line."Journal Template Name" := Batch."Journal Template Name";
        Line."Journal Batch Name" := Batch.Name;
        Item.SetRange("No.", Item."No.");
        CalculateValue.SetItemJnlLine(Line);
        CalculateValue.SetParameters(WorkDate(), 'X377-REVAL', false, "Inventory Value Calc. Per"::"Item Ledger Entry", false, false, false, "Inventory Value Calc. Base"::" ", false);
        CalculateValue.SetTableView(Item);
        CalculateValue.UseRequestPage(false);
        CalculateValue.Run();
        FindLine(Batch, Line);
        Line.Validate("Inventory Value (Revalued)", 40);
        Line.Modify(true);
        // [WHEN] [THEN] Two previews and a posting
        VerifyJournal("Message Type ori"::"Inventory.Revaluation.PreviewPost", "Message Type ori"::"Inventory.Revaluation.Post", Batch, Item."No.", FirstNo);
    end;

    [MessageHandler]
    procedure MessageHandler(Message: Text[1024])
    begin
        // Swallow the due-date message on assembly lines and the message that a posted direct transfer is deleted.
    end;

    local procedure VerifyAssembly(Implementation: Enum "No. Series Implementation"; LanguageId: Integer; Release: Boolean)
    var
        Header: Record "Assembly Header";
        Request: JsonObject;
        PreviousLanguage: Integer;
        Before: Text;
        FirstNo: Code[20];
    begin
        // [GIVEN] An assembly order with stock and an unused series
        CreateAssembly(Header, Implementation, 100, FirstNo);
        if Release then begin
            Codeunit.Run(Codeunit::"Release Assembly Document", Header);
            Header.Get(Header."Document Type", Header."No.");
        end;
        Before := AssemblySnapshot(Header);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        // [WHEN] The order is previewed twice
        PreviewAssembly(Header, Request);
        PreviewAssembly(Header, Request);
        // [THEN] The stored order is unchanged and the posting gets the first number
        Assert.AreEqual(Before, AssemblySnapshot(Header), 'The preview leaves the order unchanged.');
        PostAssembly(Header, FirstNo);
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure CreateAssembly(var Header: Record "Assembly Header"; Implementation: Enum "No. Series Implementation"; Stock: Decimal; var FirstNo: Code[20])
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
    begin
        InventoryLibrary.EnableAssembly();
        AssemblyHelper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        AssemblyHelper.CreateAssemblyOrder(Header, ParentItem."No.", 4);
        if Stock > 0 then
            AssemblyHelper.CreatePositiveAdjustment(ComponentItem."No.", Stock);
        Header."Posting No. Series" := CreateSeries(Implementation, FirstNo);
        Header.Modify(false);
        Commit();
    end;

    local procedure PreviewAssembly(Header: Record "Assembly Header"; Adjustments: JsonObject)
    var
        Request: JsonObject;
        Response: JsonObject;
        Predicted: JsonToken;
    begin
        Request := Adjustments.Clone().AsObject();
        Request.Add('documentNo', Header."No.");
        AssemblyHelper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.PreviewPost", Request, Response);
        AssertSuccess(Response);
        Response.Get('predictedNumbers', Predicted);
        Assert.AreEqual('***', Predicted.AsObject().GetText('postedAssemblyNo'), 'The preview shows a placeholder.');
    end;

    local procedure PostAssembly(Header: Record "Assembly Header"; ExpectedNo: Code[20])
    var
        PostedHeader: Record "Posted Assembly Header";
        Request: JsonObject;
        Response: JsonObject;
    begin
        Request.Add('documentNo', Header."No.");
        AssemblyHelper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Post", Request, Response);
        AssertSuccess(Response);
        PostedHeader.SetRange("Order No.", Header."No.");
        PostedHeader.FindFirst();
        Assert.AreEqual(ExpectedNo, PostedHeader."No.", 'Number of the posted assembly order.');
    end;

    local procedure AssemblySnapshot(Header: Record "Assembly Header") Result: Text
    var
        Line: Record "Assembly Line";
    begin
        Header.Get(Header."Document Type", Header."No.");
        Result := RecordText(Header);
        Line.SetRange("Document Type", Header."Document Type");
        Line.SetRange("Document No.", Header."No.");
        if Line.FindSet() then
            repeat
                Result += RecordText(Line);
            until Line.Next() = 0;
    end;

    local procedure VerifyTransfer(Implementation: Enum "No. Series Implementation"; LanguageId: Integer)
    var
        Header: Record "Transfer Header";
        OriginalSetup: Record "Inventory Setup";
        PreviousLanguage: Integer;
        Before: Text;
        ShipmentNo: Code[20];
        ReceiptNo: Code[20];
        OrderNo: Code[20];
    begin
        // [GIVEN] A released transfer order with stock and unused series
        CreateTransfer(Header, 100);
        SetTransferSeries(Implementation, OriginalSetup, ShipmentNo, ReceiptNo);
        OrderNo := Header."No.";
        Before := TransferSnapshot(Header);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        // [WHEN] The shipment is previewed twice and posted
        PreviewTransfer(Header, 'Ship', 'postedShipmentNo');
        PreviewTransfer(Header, 'Ship', 'postedShipmentNo');
        Assert.AreEqual(Before, TransferSnapshot(Header), 'The shipment preview leaves the order unchanged.');
        PostTransfer(Header, 'Ship');
        // [THEN] The posted shipment has the first number
        Assert.AreEqual(ShipmentNo, PostedShipmentNo(OrderNo), 'Shipment number.');
        // [WHEN] The receipt is previewed twice and posted
        Before := TransferSnapshot(Header);
        PreviewTransfer(Header, 'Receive', 'postedReceiptNo');
        PreviewTransfer(Header, 'Receive', 'postedReceiptNo');
        Assert.AreEqual(Before, TransferSnapshot(Header), 'The receipt preview leaves the order unchanged.');
        PostTransfer(Header, 'Receive');
        // [THEN] The posted receipt has the first number
        Assert.AreEqual(ReceiptNo, PostedReceiptNo(OrderNo), 'Receipt number.');
        GlobalLanguage(PreviousLanguage);
        RestoreTransferSeries(OriginalSetup);
    end;

    local procedure VerifyDirectDocument(Implementation: Enum "No. Series Implementation"; UsedByTwoPreviews: Integer)
    var
        Header: Record "Transfer Header";
        DirectSetup: Record "Inventory Setup";
        InventorySetup: Record "Inventory Setup";
        PostedHeader: Record "Direct Trans. Header";
        FirstNo: Code[20];
        ExpectedNo: Code[20];
        OrderNo: Code[20];
        Before: Text;
        Used: Integer;
    begin
        // [GIVEN] A direct transfer that is posted as one document
        InventoryLibrary.EnableTransferOrders();
        TransferHelper.SetDirectTransferPosting(true, DirectSetup);
        TransferHelper.CreateReleasedDirectTransfer(Header, 10);
        InventorySetup.Get();
        InventorySetup."Posted Direct Trans. Nos." := CreateSeries(Implementation, FirstNo);
        InventorySetup.Modify(false);
        Commit();
        OrderNo := Header."No.";
        Before := TransferSnapshot(Header);
        // [WHEN] It is previewed twice and then posted
        PreviewTransfer(Header, '', 'postedDirectTransferNo');
        PreviewTransfer(Header, '', 'postedDirectTransferNo');
        Assert.AreEqual(Before, TransferSnapshot(Header), 'The preview leaves the order unchanged.');
        PostTransfer(Header, '');
        // [THEN] The posted number shows how many numbers the previews used
        ExpectedNo := FirstNo;
        for Used := 1 to UsedByTwoPreviews do
            ExpectedNo := IncStr(ExpectedNo);
        PostedHeader.SetRange("Transfer Order No.", OrderNo);
        PostedHeader.FindFirst();
        Assert.AreEqual(ExpectedNo, PostedHeader."No.", 'Direct transfer number.');
        TransferHelper.RestoreDirectTransferPosting(DirectSetup);
    end;

    local procedure VerifyTransferHelp(LanguageId: Integer)
    var
        Contract: Interface "Msg Contract ori";
        Effect: JsonObject;
        Notes: Text;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Contract := "Message Type ori"::"Inventory.TransferOrder.PreviewPost";
        Contract.GetNotes(Notes);
        Contract.GetEffect(Effect);
        GlobalLanguage(PreviousLanguage);
        Assert.IsTrue(Notes.Contains('each such preview can use one number'), 'The notes name the direct transfer exception.');
        Assert.IsFalse(Notes.Contains('including posted document numbers'), 'The old promise is gone from the notes.');
        Assert.IsTrue(Format(Effect).Contains('can use one number'), 'The effect names the direct transfer exception.');
        Assert.IsFalse(Format(Effect).Contains('including posted document numbers'), 'The old promise is gone from the effect.');
    end;

    local procedure CreateTransfer(var Header: Record "Transfer Header"; Stock: Decimal)
    var
        FromLocation: Record Location;
        ToLocation: Record Location;
        InTransitLocation: Record Location;
        Item: Record Item;
    begin
        InventoryLibrary.EnableTransferOrders();
        TransferHelper.SetupLocationsAndItem(FromLocation, ToLocation, InTransitLocation, Item, Stock);
        TransferHelper.CreateTransferHeader(Header, FromLocation.Code, ToLocation.Code, InTransitLocation.Code);
        TransferHelper.CreateTransferLine(Header, Item."No.", 10);
        Codeunit.Run(Codeunit::"Release Transfer Document", Header);
        Header.Get(Header."No.");
    end;

    local procedure SetTransferSeries(Implementation: Enum "No. Series Implementation"; var OriginalSetup: Record "Inventory Setup"; var ShipmentNo: Code[20]; var ReceiptNo: Code[20])
    var
        InventorySetup: Record "Inventory Setup";
    begin
        OriginalSetup.Get();
        InventorySetup.Get();
        InventorySetup."Posted Transfer Shpt. Nos." := CreateSeries(Implementation, ShipmentNo);
        InventorySetup."Posted Transfer Rcpt. Nos." := CreateSeries(Implementation, ReceiptNo);
        InventorySetup.Modify(false);
        Commit();
    end;

    local procedure RestoreTransferSeries(OriginalSetup: Record "Inventory Setup")
    var
        InventorySetup: Record "Inventory Setup";
    begin
        InventorySetup.Get();
        InventorySetup."Posted Transfer Shpt. Nos." := OriginalSetup."Posted Transfer Shpt. Nos.";
        InventorySetup."Posted Transfer Rcpt. Nos." := OriginalSetup."Posted Transfer Rcpt. Nos.";
        InventorySetup.Modify(false);
    end;

    local procedure PreviewTransfer(Header: Record "Transfer Header"; PostingType: Text; NumberName: Text)
    var
        Request: JsonObject;
        Response: JsonObject;
        Predicted: JsonToken;
    begin
        if PostingType <> '' then
            Request.Add('postingType', PostingType);
        TransferHelper.ProcessMessage("Message Type ori"::"Inventory.TransferOrder.PreviewPost", Header."No.", Request, Response);
        AssertSuccess(Response);
        Response.Get('predictedNumbers', Predicted);
        Assert.AreEqual('***', Predicted.AsObject().GetText(NumberName), 'The preview shows a placeholder.');
    end;

    local procedure PostTransfer(Header: Record "Transfer Header"; PostingType: Text)
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        if PostingType <> '' then
            Request.Add('postingType', PostingType);
        TransferHelper.ProcessMessage("Message Type ori"::"Inventory.TransferOrder.Post", Header."No.", Request, Response);
        AssertSuccess(Response);
    end;

    local procedure TransferSnapshot(Header: Record "Transfer Header") Result: Text
    var
        Line: Record "Transfer Line";
    begin
        Header.Get(Header."No.");
        Result := RecordText(Header);
        Line.SetRange("Document No.", Header."No.");
        if Line.FindSet() then
            repeat
                Result += RecordText(Line);
            until Line.Next() = 0;
    end;

    local procedure FirstTransferItem(Header: Record "Transfer Header"): Code[20]
    var
        Line: Record "Transfer Line";
    begin
        Line.SetRange("Document No.", Header."No.");
        Line.FindFirst();
        exit(Line."Item No.");
    end;

    local procedure PostedShipmentNo(OrderNo: Code[20]): Code[20]
    var
        ShipmentHeader: Record "Transfer Shipment Header";
    begin
        ShipmentHeader.SetRange("Transfer Order No.", OrderNo);
        ShipmentHeader.FindFirst();
        exit(ShipmentHeader."No.");
    end;

    local procedure PostedReceiptNo(OrderNo: Code[20]): Code[20]
    var
        ReceiptHeader: Record "Transfer Receipt Header";
    begin
        ReceiptHeader.SetRange("Transfer Order No.", OrderNo);
        ReceiptHeader.FindFirst();
        exit(ReceiptHeader."No.");
    end;

    local procedure VerifyJournal(PreviewType: Enum "Message Type ori"; PostType: Enum "Message Type ori"; Batch: Record "Item Journal Batch"; ItemNo: Code[20]; FirstNo: Code[20])
    var
        ValueEntry: Record "Value Entry";
        Request: JsonObject;
        PostRequest: JsonObject;
        Response: JsonObject;
        Subject: Text[250];
    begin
        Commit();
        // The reclassification types take the batch names in the request, the other types take the subject
        if PreviewType = PreviewType::"Inventory.Reclassification.PreviewPost" then begin
            Request.Add('journalTemplateName', Batch."Journal Template Name");
            Request.Add('journalBatchName', Batch.Name);
            PostRequest := Request.Clone().AsObject();
        end else
            Subject := Batch."Journal Template Name" + '|' + Batch.Name;
        // [WHEN] The batch is previewed twice and then posted
        AssemblyHelper.ProcessMessage(PreviewType, Subject, Request, Response);
        AssertSuccess(Response);
        Clear(Response);
        AssemblyHelper.ProcessMessage(PreviewType, Subject, Request, Response);
        AssertSuccess(Response);
        Clear(Response);
        AssemblyHelper.ProcessMessage(PostType, Subject, PostRequest, Response);
        AssertSuccess(Response);
        // [THEN] The posted entries have the first number of the series
        ValueEntry.SetRange("Item No.", ItemNo);
        ValueEntry.FindLast();
        Assert.AreEqual(FirstNo, ValueEntry."Document No.", 'Document number of the posted journal.');
    end;

    local procedure CreateStock(var Item: Record Item)
    var
        GLSetup: Record "General Ledger Setup";
        InventorySetup: Record "Inventory Setup";
        InventoryAppSetup: Record "Inventory Setup ori";
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
    begin
        InventoryLibrary.EnablePhysicalInventory();
        InventoryLibrary.EnableCosting();
        InventoryAppSetup.Get();
        InventoryAppSetup.Reclassification := true;
        InventoryAppSetup.Modify(true);
        InventoryLibrary.RemoveOrphanedPostValueEntries();
        GLSetup.Get();
        GLSetup."Journal Templ. Name Mandatory" := false;
        GLSetup."Allow Posting From" := 0D;
        GLSetup."Allow Posting To" := 0D;
        GLSetup.Modify(false);
        InventorySetup.Get();
        InventorySetup."Automatic Cost Posting" := false;
        InventorySetup."Automatic Cost Adjustment" := InventorySetup."Automatic Cost Adjustment"::Never;
        InventorySetup.Modify(false);
        LibraryInventory.CreateItem(Item);
        CreateBatch(Batch, "Item Journal Template Type"::Item);
        LibraryInventory.CreateItemJournalLine(Line, Batch."Journal Template Name", Batch.Name, Line."Entry Type"::"Positive Adjmt.", Item."No.", 10);
        Line.Validate("Posting Date", WorkDate());
        Line.Validate("Unit Amount", 12);
        Line.Modify(true);
        LibraryInventory.PostItemJournalLine(Batch."Journal Template Name", Batch.Name);
    end;

    local procedure CreateBatch(var Batch: Record "Item Journal Batch"; JournalType: Enum "Item Journal Template Type")
    var
        JournalTemplate: Record "Item Journal Template";
    begin
        LibraryInventory.CreateItemJournalTemplateByType(JournalTemplate, JournalType);
        LibraryInventory.CreateItemJournalBatch(Batch, JournalTemplate.Name);
    end;

    local procedure FindLine(Batch: Record "Item Journal Batch"; var Line: Record "Item Journal Line")
    begin
        Line.Reset();
        Line.SetRange("Journal Template Name", Batch."Journal Template Name");
        Line.SetRange("Journal Batch Name", Batch.Name);
        Line.FindFirst();
    end;

    local procedure CreateSeries(Implementation: Enum "No. Series Implementation"; var FirstNo: Code[20]): Code[20]
    var
        NoSeries: Record "No. Series";
        NoSeriesLine: Record "No. Series Line";
        UniqueText: Text;
    begin
        UniqueText := 'T' + CopyStr(DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, 9);
        FirstNo := CopyStr(UniqueText + '-0001', 1, MaxStrLen(FirstNo));
        NoSeries.Code := CopyStr(UniqueText, 1, MaxStrLen(NoSeries.Code));
        NoSeries."Default Nos." := true;
        NoSeries.Insert(true);
        NoSeriesLine."Series Code" := NoSeries.Code;
        NoSeriesLine."Line No." := 10000;
        NoSeriesLine.Insert(true);
        NoSeriesLine.Validate("Starting No.", FirstNo);
        NoSeriesLine.Validate("Increment-by No.", 1);
        NoSeriesLine.Validate(Implementation, Implementation);
        NoSeriesLine.Modify(true);
        exit(NoSeries.Code);
    end;

    local procedure LowerCaller(var LowerPermissions: Codeunit "Library - Lower Permissions")
    begin
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('BIFROST InvPost ori');
        LowerPermissions.AddPermissionSet('D365 BUS FULL ACCESS');
    end;

    local procedure AssertSuccess(Response: JsonObject)
    begin
        Assert.AreEqual('Success', Response.GetText('status'), Format(Response));
    end;

    local procedure RecordText(SourceRecord: Variant) Result: Text
    var
        SourceRef: RecordRef;
        SourceField: FieldRef;
        Index: Integer;
    begin
        SourceRef.GetTable(SourceRecord);
        for Index := 1 to SourceRef.FieldCount() do begin
            SourceField := SourceRef.FieldIndex(Index);
            if SourceField.Class() = FieldClass::Normal then
                Result += Format(SourceField.Number()) + '=' + Format(SourceField.Value(), 0, 9) + ';';
        end;
    end;
}
