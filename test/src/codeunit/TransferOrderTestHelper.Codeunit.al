namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Finance.GeneralLedger.Account;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Setup;
using Microsoft.Inventory.Transfer;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;

/// <summary>
/// Shared test helper for Transfer Order tests.
/// Creates locations (From, To, In-Transit), items with initial stock, and transfer orders.
/// </summary>
codeunit 96904 "Transfer Order Test Helper"
{
    Access = Internal;

    var
        Assert: Codeunit "Library Assert";
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryWarehouse: Codeunit "Library - Warehouse";
        InventoryLibrary: Codeunit "Inventory Test Library ori";

    /// <summary>
    /// Creates three locations (From, To, In-Transit) and an item with positive stock at From.
    /// </summary>
    internal procedure SetupLocationsAndItem(
        var FromLocation: Record Location;
        var ToLocation: Record Location;
        var InTransitLocation: Record Location;
        var Item: Record Item;
        InitialQty: Decimal)
    begin
        CreateLocationWithPostingSetup(FromLocation, false);
        CreateLocationWithPostingSetup(ToLocation, false);
        CreateLocationWithPostingSetup(InTransitLocation, true);
        LibraryInventory.CreateItem(Item);
        if InitialQty > 0 then
            CreatePositiveAdjustment(Item."No.", FromLocation.Code, InitialQty);
    end;

    /// <summary>Creates a native warehouse location with collision-safe library numbers and independent posting accounts.</summary>
    internal procedure CreateLocationWithPostingSetup(var Location: Record Location; InTransit: Boolean)
    var
        PostingGroup: Record "Inventory Posting Group";
        PostingSetup: Record "Inventory Posting Setup";
    begin
        InventoryLibrary.PrepareLibraryGLAccountNumbers();
        if InTransit then
            LibraryWarehouse.CreateInTransitLocation(Location)
        else
            LibraryWarehouse.CreateLocationWMS(Location, false, false, false, false, false);
        // Keep the native location setup, then assign independent posting accounts.
        // Existing library-generated accounts remain untouched.
        if PostingGroup.FindSet() then
            repeat
                if not PostingSetup.Get(Location.Code, PostingGroup.Code) then
                    LibraryInventory.CreateInventoryPostingSetup(PostingSetup, Location.Code, PostingGroup.Code);
                PostingSetup.Validate("Inventory Account", CreatePostingAccount());
                PostingSetup.Validate("Inventory Account (Interim)", CreatePostingAccount());
                PostingSetup.Validate("WIP Account", CreatePostingAccount());
                PostingSetup.Validate("Material Variance Account", CreatePostingAccount());
                PostingSetup.Validate("Capacity Variance Account", CreatePostingAccount());
                PostingSetup.Modify(true);
            until PostingGroup.Next() = 0;
    end;

    local procedure CreatePostingAccount(): Code[20]
    var
        Account: Record "G/L Account";
    begin
        repeat
            Account."No." := CopyStr('X' + Format(CreateGuid(), 0, 4), 1, MaxStrLen(Account."No."));
        until not Account.Get(Account."No.");
        Account.Validate(Name, Account."No.");
        Account.Insert(true);
        exit(Account."No.");
    end;

    /// <summary>
    /// Posts a positive item-journal adjustment to seed inventory at a location.
    /// </summary>
    internal procedure CreatePositiveAdjustment(ItemNo: Code[20]; LocationCode: Code[10]; Qty: Decimal)
    var
        ItemJournalLine: Record "Item Journal Line";
        ItemJournalTemplate: Record "Item Journal Template";
        ItemJournalBatch: Record "Item Journal Batch";
    begin
        LibraryInventory.SelectItemJournalTemplateName(ItemJournalTemplate, ItemJournalTemplate.Type::Item);
        LibraryInventory.SelectItemJournalBatchName(ItemJournalBatch, ItemJournalTemplate.Type::Item, ItemJournalTemplate.Name);
        LibraryInventory.ClearItemJournal(ItemJournalTemplate, ItemJournalBatch);
        LibraryInventory.CreateItemJournalLine(
            ItemJournalLine, ItemJournalTemplate.Name, ItemJournalBatch.Name,
            "Item Ledger Entry Type"::"Positive Adjmt.", ItemNo, Qty);
        ItemJournalLine.Validate("Location Code", LocationCode);
        ItemJournalLine.Modify(true);
        LibraryInventory.PostItemJournalLine(ItemJournalTemplate.Name, ItemJournalBatch.Name);
    end;

    /// <summary>
    /// Creates a Transfer Order header with the specified locations.
    /// </summary>
    internal procedure CreateTransferHeader(
        var TransferHeader: Record "Transfer Header";
        FromLocationCode: Code[10];
        ToLocationCode: Code[10];
        InTransitLocationCode: Code[10])
    begin
        LibraryWarehouse.CreateTransferHeader(TransferHeader, FromLocationCode, ToLocationCode, InTransitLocationCode);
    end;

    /// <summary>
    /// Creates a Transfer Order line.
    /// </summary>
    internal procedure CreateTransferLine(
        var TransferHeader: Record "Transfer Header";
        ItemNo: Code[20];
        Qty: Decimal)
    var
        TransferLine: Record "Transfer Line";
    begin
        LibraryWarehouse.CreateTransferLine(TransferHeader, TransferLine, ItemNo, Qty);
    end;

    /// <summary>
    /// Dispatches a Bifrost message through the public dispatcher and returns the parsed JSON response.
    /// </summary>
    internal procedure ProcessMessage(MessageType: Enum "Message Type ori"; RequestJson: JsonObject; var ResponseJson: JsonObject)
    begin
        ProcessMessage(MessageType, '', RequestJson, GlobalLanguage(), ResponseJson);
    end;

    /// <summary>
    /// Dispatches in an explicit Windows language. Zero still means the company default, which is what a language id of 0 selects inside the dispatcher.
    /// </summary>
    internal procedure ProcessMessage(MessageType: Enum "Message Type ori"; RequestJson: JsonObject; WindowsLanguageId: Integer; var ResponseJson: JsonObject)
    begin
        ProcessMessage(MessageType, '', RequestJson, WindowsLanguageId, ResponseJson);
    end;

    /// <summary>
    /// Dispatches a Bifrost message with a subject through the public dispatcher.
    /// The subject is the document number when the message type reads it from there.
    /// </summary>
    internal procedure ProcessMessage(MessageType: Enum "Message Type ori"; Subject: Text[250]; RequestJson: JsonObject; var ResponseJson: JsonObject)
    begin
        ProcessMessage(MessageType, Subject, RequestJson, GlobalLanguage(), ResponseJson);
    end;

    /// <summary>
    /// Dispatches with a subject and an explicit Windows language id.
    /// </summary>
    internal procedure ProcessMessage(MessageType: Enum "Message Type ori"; Subject: Text[250]; RequestJson: JsonObject; WindowsLanguageId: Integer; var ResponseJson: JsonObject)
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseContentType: Text[100];
        MessageId: Guid;
        ResponseTime: Duration;
        EmptyTaskId: Guid;
        RequestText: Text;
        ResponseText: Text;
    begin
        InventoryLibrary.ConfirmRequest(MessageType, RequestJson);
        RequestJson.WriteTo(RequestText);
        if RequestText <> '' then
            RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess(
            MessageType,
            "Message Version ori"::"1.0",
            Subject,
            '',
            '',
            RequestContent,
            EmptyTaskId,
            WindowsLanguageId,
            MessageId,
            ResponseContent,
            ResponseContentType,
            ResponseTime);
        if ResponseContent.Length() > 0 then begin
            ResponseContent.GetSubText(ResponseText, 1);
            ResponseJson.ReadFrom(ResponseText);
        end;
    end;

    /// <summary>
    /// Creates a released direct transfer for the given line quantity, with matching stock at the source location.
    /// </summary>
    internal procedure CreateReleasedDirectTransfer(var TransferHeader: Record "Transfer Header"; LineQuantity: Decimal)
    var
        FromLocation: Record Location;
        ToLocation: Record Location;
        InTransitLocation: Record Location;
        Item: Record Item;
    begin
        SetupLocationsAndItem(FromLocation, ToLocation, InTransitLocation, Item, LineQuantity);
        CreateTransferHeader(TransferHeader, FromLocation.Code, ToLocation.Code, InTransitLocation.Code);
        TransferHeader.Validate("Direct Transfer", true);
        CreateTransferLine(TransferHeader, Item."No.", LineQuantity);
        Codeunit.Run(Codeunit::"Release Transfer Document", TransferHeader);
        TransferHeader.Get(TransferHeader."No.");
    end;

    /// <summary>
    /// Sets Inventory Setup direct-transfer posting and keeps a copy for restore. Fills Posted Direct Trans. Nos. from the shipment series when it is blank.
    /// </summary>
    internal procedure SetDirectTransferPosting(PostAsSingleDocument: Boolean; var OriginalSetup: Record "Inventory Setup")
    var
        InventorySetup: Record "Inventory Setup";
    begin
        OriginalSetup.Get();
        InventorySetup := OriginalSetup;
        if InventorySetup."Posted Direct Trans. Nos." = '' then
            InventorySetup."Posted Direct Trans. Nos." := InventorySetup."Posted Transfer Shpt. Nos.";
        SetPostingMode(InventorySetup, PostAsSingleDocument);
        InventorySetup.Modify(true);
    end;

    /// <summary>
    /// Restores Inventory Setup direct-transfer posting and the posted direct-transfer number series.
    /// </summary>
    internal procedure RestoreDirectTransferPosting(OriginalSetup: Record "Inventory Setup")
    var
        InventorySetup: Record "Inventory Setup";
        SetupReference: RecordRef;
        OriginalReference: RecordRef;
        PostingField: FieldRef;
        OriginalField: FieldRef;
        PostingFieldNo: Integer;
    begin
        InventorySetup.Get();
        SetupReference.GetTable(InventorySetup);
        OriginalReference.GetTable(OriginalSetup);
        PostingFieldNo := 5855;
        if SetupReference.FieldExist(5857) then
            PostingFieldNo := 5857;
        PostingField := SetupReference.Field(PostingFieldNo);
        OriginalField := OriginalReference.Field(PostingFieldNo);
        PostingField.Value := OriginalField.Value();
        SetupReference.SetTable(InventorySetup);
        InventorySetup."Posted Direct Trans. Nos." := OriginalSetup."Posted Direct Trans. Nos.";
        InventorySetup.Modify(true);
    end;
    /// <summary>Changes only setup after a BC 29 order has captured its own mode. BC 28 keeps its setup-based behavior.</summary>
    internal procedure ChangeSetupAfterOrder(TransferHeader: Record "Transfer Header"; SingleDocument: Boolean)
    var
        InventorySetup: Record "Inventory Setup";
        HeaderReference: RecordRef;
    begin
        HeaderReference.GetTable(TransferHeader);
        if not HeaderReference.FieldExist(5858) then
            exit;
        InventorySetup.Get();
        SetPostingMode(InventorySetup, SingleDocument);
        InventorySetup.Modify(true);
    end;

    local procedure SetPostingMode(var InventorySetup: Record "Inventory Setup"; SingleDocument: Boolean)
    var
        SetupReference: RecordRef;
        PostingField: FieldRef;
    begin
        SetupReference.GetTable(InventorySetup);
        if SetupReference.FieldExist(5857) then begin
            PostingField := SetupReference.Field(5857);
            if SingleDocument then
                PostingField.Value := 20
            else
                PostingField.Value := 10;
        end else begin
            PostingField := SetupReference.Field(5855);
            if SingleDocument then
                PostingField.Value := 1
            else
                PostingField.Value := 0;
        end;
        SetupReference.SetTable(InventorySetup);
    end;

    /// <summary>
    /// Sends a request in English and Icelandic and checks the coded refusal: code, parameter, received, an error text
    /// and a next step that is translated (#347).
    /// </summary>
    internal procedure VerifyRefusal(MessageType: Enum "Message Type ori"; Subject: Text[250]; RequestText: Text; ExpectedCode: Text; ExpectedParameter: Text; ExpectedReceived: Text)
    var
        English: JsonObject;
        Icelandic: JsonObject;
    begin
        VerifyRefusal(MessageType, Subject, RequestText, 1033, ExpectedCode, ExpectedParameter, ExpectedReceived, English);
        VerifyRefusal(MessageType, Subject, RequestText, 1039, ExpectedCode, ExpectedParameter, ExpectedReceived, Icelandic);
        Assert.AreNotEqual(ResponseValue(English, 'error'), ResponseValue(Icelandic, 'error'), 'The error text is translated: ' + RequestText);
        Assert.AreNotEqual(ResponseValue(English, 'nextStep'), ResponseValue(Icelandic, 'nextStep'), 'The next step is translated: ' + RequestText);
    end;

    local procedure VerifyRefusal(MessageType: Enum "Message Type ori"; Subject: Text[250]; RequestText: Text; LanguageId: Integer; ExpectedCode: Text; ExpectedParameter: Text; ExpectedReceived: Text; var Response: JsonObject)
    var
        Request: JsonObject;
        Context: Text;
    begin
        Request.ReadFrom(RequestText);
        ProcessMessage(MessageType, Subject, Request, LanguageId, Response);
        Response.WriteTo(Context);
        Context := RequestText + ' -> ' + Context;
        Assert.AreEqual('Error', ResponseValue(Response, 'status'), Context);
        Assert.AreEqual(ExpectedCode, ResponseValue(Response, 'code'), Context);
        Assert.AreEqual(ExpectedParameter, ResponseValue(Response, 'parameter'), Context);
        Assert.AreEqual(ExpectedReceived, ResponseValue(Response, 'received'), Context);
        Assert.AreNotEqual('', ResponseValue(Response, 'error'), Context);
        Assert.AreNotEqual('', ResponseValue(Response, 'nextStep'), Context);
    end;

    local procedure ResponseValue(Response: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        if Response.Get(Name, Token) then
            exit(Token.AsValue().AsText());
        exit('');
    end;
}
