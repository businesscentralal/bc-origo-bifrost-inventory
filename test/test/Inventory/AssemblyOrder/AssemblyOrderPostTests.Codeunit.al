namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Assembly.Document;
using Microsoft.Assembly.History;
using Microsoft.Assembly.Posting;
using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Tracking;
using Origo.Bifrost;
using System.Security.User;
using System.TestLibraries.Utilities;

/// <summary>
/// Unit tests for Inventory.AssemblyOrder.Post message type.
/// </summary>
codeunit 96909 "Assembly Order Post Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Helper: Codeunit "Assembly Order Test Helper";
        LotTok: Label 'OWN332', Locked = true;

    /// <summary>Issue 332: a posting date that is not allowed is refused and the order stays as it was (en-US).</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Issue332_DateNotAllowed_ChangesNothing_ENU()
    begin
        VerifyDateRefusal(1033);
    end;

    /// <summary>Issue 332: a posting date that is not allowed is refused and the order stays as it was (is-IS).</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Issue332_DateNotAllowed_ChangesNothing_ISL()
    begin
        VerifyDateRefusal(1039);
    end;

    /// <summary>Issue 332: a failure after native output leaves the order, its lines and its tracking as they were (en-US).</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Issue332_LateFailure_ChangesNothing_ENU()
    begin
        VerifyLateFailures(1033);
    end;

    /// <summary>Issue 332: a failure after native output leaves the order, its lines and its tracking as they were (is-IS).</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Issue332_LateFailure_ChangesNothing_ISL()
    begin
        VerifyLateFailures(1039);
    end;

    /// <summary>Issue 332: a quantity above the order quantity is refused and the order stays as it was.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Issue332_QuantityTooLarge_ChangesNothing()
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
        Header: Record "Assembly Header";
        Request: JsonObject;
        Response: JsonObject;
        Before: Text;
    begin
        // [GIVEN] An order for 4
        CreateOrder(ParentItem, ComponentItem, Header);
        Before := Snapshot(Header, ParentItem."No.", ComponentItem."No.");
        // [WHEN] The call asks for 5
        Request.Add('documentNo', Header."No.");
        Request.Add('quantityToAssemble', 5);
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Post", Request, Response);
        // [THEN] The quantity is refused before anything is written (#337) and nothing is changed
        Assert.AreEqual('Error', GetText(Response, 'status'), 'Too large quantity is refused.');
        Assert.AreEqual('InvalidParameter', GetText(Response, 'code'), 'Refusal code.');
        Assert.AreEqual('quantityToAssemble', GetText(Response, 'parameter'), 'Refused parameter.');
        Assert.AreEqual('5', GetText(Response, 'received'), 'Received value.');
        Assert.IsTrue(GetText(Response, 'expected').Contains('4'), 'The remaining quantity is named.');
        Assert.AreNotEqual('', GetText(Response, 'nextStep'), 'Next step.');
        Assert.AreEqual(Before, Snapshot(Header, ParentItem."No.", ComponentItem."No."), 'The refused call changes nothing.');
    end;

    /// <summary>Issue 332: a sent quantity and posting date still post a part of the order, with its item tracking.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Issue332_PartQuantity_PostsAsBefore()
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
        Header: Record "Assembly Header";
    begin
        // [GIVEN] A lot-tracked order for 4 with one lot-tracked piece
        CreateTrackedOrder(ParentItem, ComponentItem, Header);
        // [WHEN] [THEN] One piece is posted on the sent date
        PostOnePieceAndVerify(Header, ParentItem."No.");
    end;

    /// <summary>Issue 332: a caller with the shipped Bifrost sets gets the same rollback and the same success.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Issue332_RestrictedCaller_RollsBackAndPosts()
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
        Header: Record "Assembly Header";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        // [GIVEN] A caller with BIFROST Full, BIFROST InvPost and full business rights, but not SUPER
        LowerPermissions.SetOutsideO365Scope();
        CreateTrackedOrder(ParentItem, ComponentItem, Header);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('BIFROST InvPost ori');
        LowerPermissions.AddPermissionSet('D365 BUS FULL ACCESS');
        // [WHEN] [THEN] A late failure changes nothing, and the next call posts
        VerifyLateFailure(Header, ParentItem."No.", ComponentItem."No.", true, false);
        PostOnePieceAndVerify(Header, ParentItem."No.");
        LowerPermissions.SetOutsideO365Scope();
    end;

    /// <summary>Issue 394: Post refuses a quantity to assemble of 0, in English and Icelandic.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_AC01_PostZero_IsRefused()
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
        Header: Record "Assembly Header";
        Request: JsonObject;
    begin
        // [GIVEN] An order for 4 with 2 saved as quantity to assemble
        CreatePartOrder(ParentItem, ComponentItem, Header);
        // [WHEN] [THEN] A call with 0 is refused
        Request.Add('documentNo', Header."No.");
        Helper.VerifyNotPositiveRefused("Message Type ori"::"Inventory.AssemblyOrder.Post", Request, 0, '0');
    end;

    /// <summary>Issue 394: Post refuses a negative quantity to assemble, also one just below 0.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_AC02_PostNegative_IsRefused()
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
        Header: Record "Assembly Header";
        Request: JsonObject;
        SmallRequest: JsonObject;
    begin
        // [GIVEN] An order for 4 with 2 saved as quantity to assemble
        CreatePartOrder(ParentItem, ComponentItem, Header);
        // [WHEN] [THEN] A call with a negative value is refused
        Request.Add('documentNo', Header."No.");
        Helper.VerifyNotPositiveRefused("Message Type ori"::"Inventory.AssemblyOrder.Post", Request, -1, '-1');
        SmallRequest.Add('documentNo', Header."No.");
        Helper.VerifyNotPositiveRefused("Message Type ori"::"Inventory.AssemblyOrder.Post", SmallRequest, -0.00001, '-0.00001');
    end;

    /// <summary>Issue 394: a refused Post changes nothing, also when a posting date is sent with it.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_AC03_PostZero_ChangesNothing()
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
        Header: Record "Assembly Header";
        Request: JsonObject;
        Before: Text;
    begin
        // [GIVEN] A lot-tracked order
        CreateTrackedOrder(ParentItem, ComponentItem, Header);
        Before := Snapshot(Header, ParentItem."No.", ComponentItem."No.");
        // [WHEN] The call sends 0 and another posting date
        Request.Add('postingDate', Format(WorkDate() + 1, 0, 9));
        Request.Add('documentNo', Header."No.");
        Helper.VerifyNotPositiveRefused("Message Type ori"::"Inventory.AssemblyOrder.Post", Request, 0, '0');
        // [THEN] The order, its lines, its item tracking and the entries are as before
        Assert.AreEqual(Before, Snapshot(Header, ParentItem."No.", ComponentItem."No."), 'The refused call changes nothing.');
    end;

    /// <summary>Issue 394: Post without the key posts the quantity saved on the order.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_AC06_PostOmitted_UsesSavedQuantity()
    var
        Request: JsonObject;
    begin
        VerifyPostsSavedQuantity(Request);
    end;

    /// <summary>Issue 394: Post with null posts the quantity saved on the order.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_AC07_PostNull_UsesSavedQuantity()
    var
        Request: JsonObject;
        NullValue: JsonValue;
    begin
        NullValue.SetValueToNull();
        Request.Add('quantityToAssemble', NullValue);
        VerifyPostsSavedQuantity(Request);
    end;

    /// <summary>Issue 394: Post with an empty text posts the quantity saved on the order.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_AC08_PostEmptyText_UsesSavedQuantity()
    var
        Request: JsonObject;
    begin
        Request.Add('quantityToAssemble', '');
        VerifyPostsSavedQuantity(Request);
    end;

    /// <summary>Issue 394: a caller with the shipped Bifrost sets, without SUPER, gets the same refusal.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_AC11_RestrictedCaller_IsRefused()
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
        Header: Record "Assembly Header";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Request: JsonObject;
    begin
        // [GIVEN] A caller with BIFROST Full, BIFROST InvPost and full business rights, but not SUPER
        LowerPermissions.SetOutsideO365Scope();
        CreatePartOrder(ParentItem, ComponentItem, Header);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('BIFROST InvPost ori');
        LowerPermissions.AddPermissionSet('D365 BUS FULL ACCESS');
        // [WHEN] [THEN] A call with 0 is refused
        Request.Add('documentNo', Header."No.");
        Helper.VerifyNotPositiveRefused("Message Type ori"::"Inventory.AssemblyOrder.Post", Request, 0, '0');
        LowerPermissions.SetOutsideO365Scope();
    end;

    /// <summary>Issue 394: the Post help lists the refusal.</summary>
    [Test]
    procedure Scenario_AC12_PostHelp_ListsRefusal()
    begin
        Helper.VerifyHelpListsNotPositive("Message Type ori"::"Inventory.AssemblyOrder.Post");
    end;

    /// <summary>Issue 394: the Post help no longer says that the value is used only when greater than zero.</summary>
    [Test]
    procedure Scenario_AC14_PostHelp_OldRuleGone()
    var
        Contract: Interface "Msg Contract ori";
        Notes: Text;
        ParameterText: Text;
    begin
        Contract := "Message Type ori"::"Inventory.AssemblyOrder.Post";
        Assert.IsTrue(Contract.GetNotes(Notes), 'The notes chapter is filled.');
        Assert.IsFalse(Notes.Contains('only when greater than zero'), Notes);
        Assert.IsTrue(Notes.Contains('0 or below is refused'), Notes);
        ParameterText := Helper.QuantityParameterHelp("Message Type ori"::"Inventory.AssemblyOrder.Post");
        Assert.IsTrue(ParameterText.Contains('0 or below is refused'), ParameterText);
        Assert.IsFalse(ParameterText.Contains('only when greater than zero'), ParameterText);
    end;

    local procedure VerifyPostsSavedQuantity(Request: JsonObject)
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
        Header: Record "Assembly Header";
        PostedHeader: Record "Posted Assembly Header";
        Response: JsonObject;
    begin
        // [GIVEN] An order for 4 with 2 saved as quantity to assemble
        CreatePartOrder(ParentItem, ComponentItem, Header);
        // [WHEN] The order is posted without a quantity
        Request.Add('documentNo', Header."No.");
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Post", Request, Response);
        // [THEN] The saved quantity is posted, not the whole quantity
        Assert.AreEqual('Success', GetText(Response, 'status'), 'The order posts.');
        PostedHeader.SetRange("Order No.", Header."No.");
        PostedHeader.FindFirst();
        Assert.AreEqual(1, PostedHeader.Count(), 'One posted document.');
        Assert.AreEqual(2, PostedHeader.Quantity, 'The saved quantity is posted.');
        Header.Get(Header."Document Type", Header."No.");
        Assert.AreEqual(2, Header."Remaining Quantity", 'The rest is still on the order.');
    end;

    local procedure CreatePartOrder(var ParentItem: Record Item; var ComponentItem: Record Item; var Header: Record "Assembly Header")
    begin
        CreateOrder(ParentItem, ComponentItem, Header);
        Header.Validate("Quantity to Assemble", 2);
        Header.Modify(true);
    end;

    local procedure VerifyDateRefusal(LanguageId: Integer)
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
        Header: Record "Assembly Header";
        PostedHeader: Record "Posted Assembly Header";
        GLSetup: Record "General Ledger Setup";
        UserSetup: Record "User Setup";
        AssemblyPost: Codeunit "Assembly-Post";
        Request: JsonObject;
        Response: JsonObject;
        RefusedDate: Date;
        PreviousFrom: Date;
        PreviousTo: Date;
        Before: Text;
        PreviousLanguage: Integer;
    begin
        // [GIVEN] An order for 4, and posting is only allowed from the work date
        CreateOrder(ParentItem, ComponentItem, Header);
        if UserSetup.Get(UserId()) then begin
            UserSetup."Allow Posting From" := 0D;
            UserSetup."Allow Posting To" := 0D;
            UserSetup.Modify(false);
        end;
        GLSetup.Get();
        PreviousFrom := GLSetup."Allow Posting From";
        PreviousTo := GLSetup."Allow Posting To";
        GLSetup."Allow Posting From" := WorkDate();
        GLSetup."Allow Posting To" := 0D;
        GLSetup.Modify(false);
        RefusedDate := CalcDate('<-1M>', WorkDate());
        Before := Snapshot(Header, ParentItem."No.", ComponentItem."No.");
        // [WHEN] The call asks for 1 on an earlier date
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Request.Add('documentNo', Header."No.");
        Request.Add('quantityToAssemble', 1);
        Request.Add('postingDate', Format(RefusedDate, 0, 9));
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Post", Request, Response);
        // [THEN] The refusal has the native text, and nothing is changed
        Assert.AreEqual('Error', GetText(Response, 'status'), 'The date is refused.');
        Assert.AreEqual('BusinessCentralError', GetText(Response, 'code'), 'Refusal code.');
        Assert.AreEqual(Before, Snapshot(Header, ParentItem."No.", ComponentItem."No."), 'The refused call changes nothing.');
        Commit();
        Header.Get(Header."Document Type", Header."No.");
        AssemblyPost.SetPostingDate(true, RefusedDate);
        AssemblyPost.SetSuppressCommit(true);
        asserterror AssemblyPost.Run(Header);
        Assert.AreEqual(GetLastErrorText(), GetText(Response, 'error'), 'The refusal keeps the native text.');
        GlobalLanguage(PreviousLanguage);
        // [THEN] The next call without a quantity posts all 4
        GLSetup.Get();
        GLSetup."Allow Posting From" := PreviousFrom;
        GLSetup."Allow Posting To" := PreviousTo;
        GLSetup.Modify(false);
        Clear(Request);
        Clear(Response);
        Request.Add('documentNo', Header."No.");
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Post", Request, Response);
        Assert.AreEqual('Success', GetText(Response, 'status'), 'The next posting succeeds.');
        PostedHeader.SetRange("Order No.", Header."No.");
        PostedHeader.FindFirst();
        Assert.AreEqual(4, PostedHeader.Quantity, 'The next posting assembles the whole quantity.');
    end;

    local procedure VerifyLateFailures(LanguageId: Integer)
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
        Header: Record "Assembly Header";
        PreviousLanguage: Integer;
    begin
        // [GIVEN] A lot-tracked order for 4 that is still open, without a posting number
        CreateTrackedOrder(ParentItem, ComponentItem, Header);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        // [WHEN] [THEN] A failure after output, at the end, and after a commit from another app all change nothing
        VerifyLateFailure(Header, ParentItem."No.", ComponentItem."No.", false, false);
        VerifyLateFailure(Header, ParentItem."No.", ComponentItem."No.", true, false);
        VerifyLateFailure(Header, ParentItem."No.", ComponentItem."No.", true, true);
        // [WHEN] [THEN] The same holds for a released order
        Codeunit.Run(Codeunit::"Release Assembly Document", Header);
        VerifyLateFailure(Header, ParentItem."No.", ComponentItem."No.", true, false);
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure VerifyLateFailure(var Header: Record "Assembly Header"; ParentNo: Code[20]; ComponentNo: Code[20]; AtEnd: Boolean; TryCommit: Boolean)
    var
        Observer: Codeunit "Inventory Cost Write Observer";
        Request: JsonObject;
        Response: JsonObject;
        Before: Text;
    begin
        Before := Snapshot(Header, ParentNo, ComponentNo);
        if AtEnd then
            Observer.SetAssemblyFinalizeFailure(Header."No.", TryCommit)
        else
            Observer.SetAssemblyPostFailure(Header."No.");
        BindSubscription(Observer);
        Request.Add('documentNo', Header."No.");
        Request.Add('quantityToAssemble', 1);
        Request.Add('postingDate', Format(WorkDate() + 1, 0, 9));
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Post", Request, Response);
        UnbindSubscription(Observer);
        Assert.AreEqual('Error', GetText(Response, 'status'), 'The late failure is returned.');
        Assert.AreEqual('BusinessCentralError', GetText(Response, 'code'), 'Late failure code.');
        if AtEnd then
            Assert.AreEqual('Owned assembly posting failure at the end.', GetText(Response, 'error'), 'The failure comes at the end of the posting.')
        else
            Assert.AreEqual('Owned assembly posting failure after output.', GetText(Response, 'error'), 'The failure comes after the output is posted.');
        Assert.AreEqual(Before, Snapshot(Header, ParentNo, ComponentNo), 'The failed call changes nothing.');
        Header.Get(Header."Document Type", Header."No.");
    end;

    local procedure PostOnePieceAndVerify(var Header: Record "Assembly Header"; ParentNo: Code[20])
    var
        PostedHeader: Record "Posted Assembly Header";
        Entry: Record "Item Ledger Entry";
        Request: JsonObject;
        Response: JsonObject;
    begin
        Request.Add('documentNo', Header."No.");
        Request.Add('quantityToAssemble', 1);
        Request.Add('postingDate', Format(WorkDate() + 1, 0, 9));
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Post", Request, Response);
        Assert.AreEqual('Success', GetText(Response, 'status'), 'The part posts.');
        PostedHeader.SetRange("Order No.", Header."No.");
        PostedHeader.FindFirst();
        Assert.AreEqual(1, PostedHeader.Count(), 'One posted document.');
        Assert.AreEqual(PostedHeader."No.", GetText(Response, 'postedDocumentNo'), 'Posted number in the answer.');
        Assert.AreEqual(Format(WorkDate() + 1, 0, 9), GetText(Response, 'postingDate'), 'Posting date in the answer.');
        Assert.AreEqual(1, PostedHeader.Quantity, 'Posted quantity.');
        Assert.AreEqual(WorkDate() + 1, PostedHeader."Posting Date", 'Posted date.');
        Entry.SetRange("Item No.", ParentNo);
        Entry.FindFirst();
        Assert.AreEqual(1, Entry.Quantity, 'Output entry quantity.');
        Assert.AreEqual(LotTok, Entry."Lot No.", 'Output entry lot.');
        Header.Get(Header."Document Type", Header."No.");
        Assert.AreEqual(1, Header."Assembled Quantity", 'Assembled quantity on the order.');
        Assert.AreEqual(3, Header."Quantity to Assemble", 'Remaining quantity to assemble.');
    end;

    local procedure CreateOrder(var ParentItem: Record Item; var ComponentItem: Record Item; var Header: Record "Assembly Header")
    begin
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        Helper.CreatePositiveAdjustment(ComponentItem."No.", 100);
        Helper.CreateAssemblyOrder(Header, ParentItem."No.", 4);
        Header.Get(Header."Document Type", Header."No.");
        Assert.AreEqual(4, Header."Quantity to Assemble", 'The fixture starts with the whole quantity.');
    end;

    local procedure CreateTrackedOrder(var ParentItem: Record Item; var ComponentItem: Record Item; var Header: Record "Assembly Header")
    var
        TrackingCode: Record "Item Tracking Code";
        Line: Record "Assembly Line";
        JournalLine: Record "Item Journal Line";
        JournalTemplate: Record "Item Journal Template";
        JournalBatch: Record "Item Journal Batch";
        LibraryInventory: Codeunit "Library - Inventory";
    begin
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        if not TrackingCode.Get(LotTok) then begin
            TrackingCode.Code := LotTok;
            TrackingCode.Validate("Lot Specific Tracking", true);
            TrackingCode.Insert(true);
        end;
        ParentItem.Validate("Item Tracking Code", TrackingCode.Code);
        ParentItem.Modify(true);
        ComponentItem.Validate("Item Tracking Code", TrackingCode.Code);
        ComponentItem.Modify(true);

        LibraryInventory.SelectItemJournalTemplateName(JournalTemplate, JournalTemplate.Type::Item);
        LibraryInventory.SelectItemJournalBatchName(JournalBatch, JournalTemplate.Type::Item, JournalTemplate.Name);
        LibraryInventory.ClearItemJournal(JournalTemplate, JournalBatch);
        LibraryInventory.CreateItemJournalLine(
            JournalLine, JournalTemplate.Name, JournalBatch.Name, "Item Ledger Entry Type"::"Positive Adjmt.", ComponentItem."No.", 100);
        AddLot(
            Database::"Item Journal Line", JournalLine."Entry Type".AsInteger(), JournalLine."Journal Template Name", JournalLine."Journal Batch Name",
            JournalLine."Line No.", ComponentItem."No.", 100);
        LibraryInventory.PostItemJournalLine(JournalTemplate.Name, JournalBatch.Name);

        Helper.CreateAssemblyOrder(Header, ParentItem."No.", 4);
        Header.Get(Header."Document Type", Header."No.");
        AddLot(Database::"Assembly Header", Header."Document Type".AsInteger(), Header."No.", '', 0, ParentItem."No.", 1);
        Line.SetRange("Document Type", Header."Document Type");
        Line.SetRange("Document No.", Header."No.");
        Line.FindFirst();
        AddLot(Database::"Assembly Line", Line."Document Type".AsInteger(), Line."Document No.", '', Line."Line No.", ComponentItem."No.", 1);
    end;

    local procedure AddLot(SourceType: Integer; SourceSubtype: Integer; SourceId: Code[20]; BatchName: Code[10]; SourceLineNo: Integer; ItemNo: Code[20]; Quantity: Decimal)
    var
        LotEntry: Record "Reservation Entry";
        CreateReservEntry: Codeunit "Create Reserv. Entry";
    begin
        LotEntry."Lot No." := LotTok;
        CreateReservEntry.CreateReservEntryFor(SourceType, SourceSubtype, SourceId, BatchName, 0, SourceLineNo, 1, Quantity, Quantity, LotEntry);
        CreateReservEntry.CreateEntry(ItemNo, '', '', '', WorkDate(), WorkDate(), 0, "Reservation Status"::Surplus);
    end;

    /// <summary>Every stored field of the order, its lines and its tracking, and the entries of the two owned items.</summary>
    local procedure Snapshot(Header: Record "Assembly Header"; ParentNo: Code[20]; ComponentNo: Code[20]): Text
    var
        Line: Record "Assembly Line";
        TrackingEntry: Record "Reservation Entry";
        TrackingSpecification: Record "Tracking Specification";
        PostedHeader: Record "Posted Assembly Header";
        PostedLine: Record "Posted Assembly Line";
        Entry: Record "Item Ledger Entry";
        ValueEntry: Record "Value Entry";
        Result: TextBuilder;
    begin
        Header.SetRecFilter();
        AppendRows(Header, Result);
        Line.SetRange("Document Type", Header."Document Type");
        Line.SetRange("Document No.", Header."No.");
        AppendRows(Line, Result);
        TrackingEntry.SetFilter("Item No.", '%1|%2', ParentNo, ComponentNo);
        AppendRows(TrackingEntry, Result);
        TrackingSpecification.SetFilter("Item No.", '%1|%2', ParentNo, ComponentNo);
        AppendRows(TrackingSpecification, Result);
        PostedHeader.SetRange("Order No.", Header."No.");
        AppendRows(PostedHeader, Result);
        PostedLine.SetRange("Order No.", Header."No.");
        AppendRows(PostedLine, Result);
        Entry.SetFilter("Item No.", '%1|%2', ParentNo, ComponentNo);
        AppendRows(Entry, Result);
        ValueEntry.SetFilter("Item No.", '%1|%2', ParentNo, ComponentNo);
        AppendRows(ValueEntry, Result);
        exit(Result.ToText());
    end;

    local procedure AppendRows(RecordVariant: Variant; var Result: TextBuilder)
    var
        RecRef: RecordRef;
        FldRef: FieldRef;
        Index: Integer;
    begin
        RecRef.GetTable(RecordVariant);
        Result.AppendLine(StrSubstNo('%1: %2', RecRef.Number(), RecRef.Count()));
        if not RecRef.FindSet() then
            exit;
        repeat
            for Index := 1 to RecRef.FieldCount() do begin
                FldRef := RecRef.FieldIndex(Index);
                if (FldRef.Class() = FieldClass::Normal) and not (FldRef.Type() in [FieldType::Blob, FieldType::Media, FieldType::MediaSet]) then
                    Result.Append(StrSubstNo('%1=%2;', FldRef.Number(), Format(FldRef.Value(), 0, 9)));
            end;
            Result.AppendLine();
        until RecRef.Next() = 0;
    end;

    local procedure GetText(Response: JsonObject; PropertyName: Text): Text
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Response.Get(PropertyName, Token), 'Missing in the answer: ' + PropertyName);
        exit(Token.AsValue().AsText());
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure UndoAssembly_NativeFailureRollsBackEntriesAndHeader()
    begin
        VerifyAssemblyUndo(true);
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure UndoAssembly_PostsReversingEntries()
    begin
        VerifyAssemblyUndo(false);
    end;

    local procedure VerifyAssemblyUndo(InjectFailure: Boolean)
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
        Header: Record "Assembly Header";
        PostedHeader: Record "Posted Assembly Header";
        Entries: Record "Item Ledger Entry";
        Observer: Codeunit "Inventory Cost Write Observer";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        BeforeCount: Integer;
    begin
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        Helper.CreateAssemblyOrder(Header, ParentItem."No.", 1);
        Helper.CreatePositiveAdjustment(ComponentItem."No.", 100);
        Request.Add('documentNo', Header."No.");
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Post", Request, Response);
        Response.Get('status', Token);
        Assert.AreEqual('Success', Token.AsValue().AsText(), 'Owned assembly fixture posts.');
        PostedHeader.SetRange("Order No.", Header."No.");
        PostedHeader.FindFirst();
        BeforeCount := Entries.Count();
        if InjectFailure then begin
            Observer.SetUndoFailure('', PostedHeader."No.");
            BindSubscription(Observer);
        end;
        Clear(Request);
        Clear(Response);
        Request.Add('documentNo', PostedHeader."No.");
        Helper.ProcessMessage("Message Type ori"::"Inventory.Assembly.UndoPost", Request, Response);
        if InjectFailure then
            UnbindSubscription(Observer);
        PostedHeader.Get(PostedHeader."No.");
        Response.Get('status', Token);
        if InjectFailure then begin
            Assert.AreEqual('Error', Token.AsValue().AsText(), 'Injected native failure returned.');
            Response.Get('error', Token);
            Assert.AreNotEqual(0, StrPos(Token.AsValue().AsText(), 'Owned assembly undo failure'), 'Failure occurred after native undo writes.');
            Assert.IsFalse(PostedHeader.Reversed, 'Header reversal rolls back.');
            Assert.AreEqual(BeforeCount, Entries.Count(), 'Native reversing entries roll back.');
        end else begin
            Assert.AreEqual('Success', Token.AsValue().AsText(), 'Undo succeeds.');
            Assert.IsTrue(PostedHeader.Reversed, 'Native header reversal saved.');
            Assert.IsTrue(Entries.Count() > BeforeCount, 'Native reversing entries saved.');
        end;
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Post_OrderWithStock_ReturnsSuccess()
    var
        ParentItem, ComponentItem : Record Item;
        AssemblyHeader: Record "Assembly Header";
        RequestJson, ResponseJson : JsonObject;
        StatusToken: JsonToken;
    begin
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        Helper.CreateAssemblyOrder(AssemblyHeader, ParentItem."No.", 1);
        Helper.CreatePositiveAdjustment(ComponentItem."No.", 100);

        RequestJson.Add('documentNo', AssemblyHeader."No.");
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Post", RequestJson, ResponseJson);

        Assert.IsTrue(ResponseJson.Get('status', StatusToken), 'status missing');
        Assert.AreEqual('Success', StatusToken.AsValue().AsText(), 'Status should be Success');
    end;

    [Test]
    procedure Post_MissingIdentifier_ReturnsError()
    var
        RequestJson, ResponseJson : JsonObject;
        StatusToken: JsonToken;
    begin
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Post", RequestJson, ResponseJson);
        Assert.IsTrue(ResponseJson.Get('status', StatusToken), 'status missing');
        Assert.AreEqual('Error', StatusToken.AsValue().AsText(), 'Status should be Error');
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_AC03_RecreateTrue_RestoresOrder_EN()
    begin
        // Issue #39 AC03 | Time: WorkDate for posting | Risk: None.
        VerifyRecreateOrder(true, 1033);
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_AC03_RecreateTrue_RestoresOrder_IS()
    begin
        // Issue #39 AC03 | Time: WorkDate for posting | Risk: None.
        VerifyRecreateOrder(true, 1039);
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_AC03_RecreateFalse_LeavesOrderAbsent()
    begin
        // Issue #39 AC03 | Time: WorkDate for posting | Risk: None.
        VerifyRecreateOrder(false, 1033);
    end;

    local procedure VerifyRecreateOrder(RecreateOrder: Boolean; LanguageId: Integer)
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
        Header: Record "Assembly Header";
        PostedHeader: Record "Posted Assembly Header";
        Entries: Record "Item Ledger Entry";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        OrderNo: Code[20];
        BeforeCount: Integer;
        PreviousLanguage: Integer;
    begin
        // [GIVEN] A posted assembly whose original order has been deleted by standard posting.
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        Helper.CreateAssemblyOrder(Header, ParentItem."No.", 1);
        Helper.CreatePositiveAdjustment(ComponentItem."No.", 10);
        OrderNo := Header."No.";
        Request.Add('documentNo', OrderNo);
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Post", Request, Response);
        Response.Get('status', Token);
        Assert.AreEqual('Success', Token.AsValue().AsText(), 'Fixture posted.');
        PostedHeader.SetRange("Order No.", OrderNo);
        PostedHeader.FindFirst();
        Assert.IsFalse(Header.Get(Header."Document Type"::Order, OrderNo), 'Native full posting removes original order.');
        BeforeCount := Entries.Count();
        Clear(Request);
        Clear(Response);
        Request.Add('documentNo', PostedHeader."No.");
        Request.Add('recreateOrder', RecreateOrder);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        // [WHEN] The public undo dispatch receives an explicit recreation preference.
        Helper.ProcessMessage("Message Type ori"::"Inventory.Assembly.UndoPost", Request, Response);
        GlobalLanguage(PreviousLanguage);
        // [THEN] Native undo posts corrective entries and applies the preference.
        Response.Get('status', Token);
        Assert.AreEqual('Success', Token.AsValue().AsText(), 'Undo succeeds.');
        PostedHeader.Get(PostedHeader."No.");
        Assert.IsTrue(PostedHeader.Reversed, 'Posted document remains and is reversed.');
        Assert.IsTrue(Entries.Count() > BeforeCount, 'Corrective item entries posted.');
        Assert.AreEqual(RecreateOrder, Header.Get(Header."Document Type"::Order, OrderNo), 'Original order recreation matches request.');
        if RecreateOrder then begin
            Assert.AreEqual(1, Header.Quantity, 'Recreated quantity.');
            Assert.AreEqual(0, Header."Assembled Quantity", 'Recreated order is not posted.');
        end;
    end;

    [Test]
    procedure Scenario_AC04_InvalidRecreate_RefusedBeforeLookup()
    var
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        // Issue #39 AC04 | Time: no date dependency | Risk: None.
        // [GIVEN] A correctly typed document number and a string instead of a boolean.
        Request.Add('documentNo', 'OWN39-NOT-FOUND');
        Request.Add('recreateOrder', 'true');
        // [WHEN] The public message validates its input.
        Helper.ProcessMessage("Message Type ori"::"Inventory.Assembly.UndoPost", Request, Response);
        // [THEN] Invalid input is refused before the document lookup or native undo.
        Response.Get('code', Token);
        Assert.AreEqual('InvalidParameterFormat', Token.AsValue().AsText(), 'Boolean strings must not be accepted.');
        Response.Get('parameter', Token);
        Assert.AreEqual('recreateOrder', Token.AsValue().AsText(), 'Error identifies the invalid option.');
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_AC05_ConsumedOutput_UndoRefused()
    var
        Parent: Record Item;
        Component: Record Item;
        Header: Record "Assembly Header";
        Posted: Record "Posted Assembly Header";
        Entries: Record "Item Ledger Entry";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        BeforeCount: Integer;
    begin
        // Issue #39 AC05 | Time: WorkDate for native posting | Risk: None.
        // [GIVEN] A real assembly output consumed by a subsequent native item journal posting.
        Helper.CreateAssemblyItemWithBOM(Parent, Component);
        Helper.CreateAssemblyOrder(Header, Parent."No.", 1);
        Helper.CreatePositiveAdjustment(Component."No.", 10);
        Request.Add('documentNo', Header."No.");
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Post", Request, Response);
        Response.Get('status', Token);
        Assert.AreEqual('Success', Token.AsValue().AsText(), 'Fixture assembly posted.');
        Posted.SetRange("Order No.", Header."No.");
        Posted.FindFirst();
        Helper.CreatePositiveAdjustment(Parent."No.", -1);
        BeforeCount := Entries.Count();
        Clear(Request);
        Clear(Response);
        Request.Add('documentNo', Posted."No.");
        Request.Add('recreateOrder', true);
        // [WHEN] The public message asks native undo to reverse consumed output.
        Helper.ProcessMessage("Message Type ori"::"Inventory.Assembly.UndoPost", Request, Response);
        // [THEN] Native constraints refuse the operation and no partial correction is retained.
        Response.Get('code', Token);
        Assert.AreEqual('BusinessCentralError', Token.AsValue().AsText(), 'Native consumed-output constraint remains active.');
        Posted.Get(Posted."No.");
        Assert.IsFalse(Posted.Reversed, 'Consumed assembly is not reversed.');
        Assert.AreEqual(BeforeCount, Entries.Count(), 'Refusal creates no reversing entries.');
        Assert.IsFalse(Header.Get(Header."Document Type"::Order, Header."No."), 'Refusal recreates no order.');
    end;

    [MessageHandler]
    procedure MessageHandler(Message: Text[1024])
    begin
        // Swallow BC base-app informational messages (e.g. due-date warning on assembly lines).
    end;
}
