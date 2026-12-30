namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.BOM;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Origo.Bifrost;
using System.TestLibraries.Utilities;

/// <summary>
/// Shared test helper for Assembly Order tests.
/// Creates assembly items with BOM, locations, assembly headers, and seeds component stock.
/// </summary>
codeunit 96903 "Assembly Order Test Helper"
{
    Access = Internal;

    var
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryAssembly: Codeunit "Library - Assembly";

    /// <summary>
    /// Creates a parent (assembly) item with a BOM composed of one component item.
    /// </summary>
    /// <param name="ParentItem">Parent (assembled) item.</param>
    /// <param name="ComponentItem">Component item used in the BOM.</param>
    internal procedure CreateAssemblyItemWithBOM(var ParentItem: Record Item; var ComponentItem: Record Item)
    var
        BOMComponent: Record "BOM Component";
    begin
        LibraryInventory.CreateItem(ComponentItem);
        LibraryInventory.CreateItem(ParentItem);
        ParentItem.Validate("Replenishment System", ParentItem."Replenishment System"::Assembly);
        ParentItem.Validate("Assembly Policy", ParentItem."Assembly Policy"::"Assemble-to-Stock");
        ParentItem.Modify(true);
        LibraryAssembly.CreateAssemblyListComponent(
            BOMComponent.Type::Item, ComponentItem."No.", ParentItem."No.", '', BOMComponent."Resource Usage Type", 1, true);
    end;

    /// <summary>
    /// Creates an Assembly Order header (Document Type = Order) for the given parent item.
    /// </summary>
    internal procedure CreateAssemblyOrder(var AssemblyHeader: Record "Assembly Header"; ItemNo: Code[20]; Qty: Decimal)
    begin
        LibraryAssembly.CreateAssemblyHeader(AssemblyHeader, WorkDate(), ItemNo, '', Qty, '');
    end;

    /// <summary>
    /// Posts a positive item-journal adjustment to seed component inventory.
    /// </summary>
    internal procedure CreatePositiveAdjustment(ItemNo: Code[20]; Qty: Decimal)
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
        LibraryInventory.PostItemJournalLine(ItemJournalTemplate.Name, ItemJournalBatch.Name);
    end;

    /// <summary>
    /// Sends a quantityToAssemble of 0 or below in English and Icelandic and checks the whole refusal (#394).
    /// </summary>
    /// <param name="MessageType">Inventory.AssemblyOrder.Post or Inventory.AssemblyOrder.PreviewPost.</param>
    /// <param name="RequestJson">The request; quantityToAssemble is added to it.</param>
    /// <param name="Quantity">The quantity to send, 0 or below.</param>
    /// <param name="Received">The value the refusal must return as received.</param>
    internal procedure VerifyNotPositiveRefused(MessageType: Enum "Message Type ori"; RequestJson: JsonObject; Quantity: Decimal; Received: Text)
    var
        Assert: Codeunit "Library Assert";
        English: JsonObject;
        Icelandic: JsonObject;
        PreviousLanguage: Integer;
    begin
        RequestJson.Add('quantityToAssemble', Quantity);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        ProcessMessage(MessageType, RequestJson, English);
        GlobalLanguage(1039);
        ProcessMessage(MessageType, RequestJson, Icelandic);
        GlobalLanguage(PreviousLanguage);
        VerifyNotPositiveFields(English, Received);
        VerifyNotPositiveFields(Icelandic, Received);
        Assert.AreNotEqual(TextOf(English, 'error'), TextOf(Icelandic, 'error'), 'error is translated.');
        Assert.AreNotEqual(TextOf(English, 'expected'), TextOf(Icelandic, 'expected'), 'expected is translated.');
        Assert.AreNotEqual(TextOf(English, 'nextStep'), TextOf(Icelandic, 'nextStep'), 'nextStep is translated.');
    end;

    local procedure VerifyNotPositiveFields(ResponseJson: JsonObject; Received: Text)
    var
        Assert: Codeunit "Library Assert";
        Context: Text;
    begin
        ResponseJson.WriteTo(Context);
        Assert.AreEqual('Error', TextOf(ResponseJson, 'status'), Context);
        Assert.AreEqual('InvalidParameter', TextOf(ResponseJson, 'code'), Context);
        Assert.AreEqual('quantityToAssemble', TextOf(ResponseJson, 'parameter'), Context);
        Assert.AreEqual(Received, TextOf(ResponseJson, 'received'), Context);
        Assert.IsTrue(TextOf(ResponseJson, 'error').Contains(Received), Context);
        Assert.AreNotEqual('', TextOf(ResponseJson, 'expected'), Context);
        Assert.IsTrue(TextOf(ResponseJson, 'nextStep').Contains('quantityToAssemble'), Context);
    end;

    /// <summary>
    /// Checks that the help of a message type lists InvalidParameter for a quantityToAssemble of 0 or below (#394).
    /// </summary>
    /// <param name="MessageType">The message type.</param>
    internal procedure VerifyHelpListsNotPositive(MessageType: Enum "Message Type ori")
    var
        Assert: Codeunit "Library Assert";
        Contract: Interface "Msg Contract ori";
        Errors: JsonArray;
        Entry: JsonToken;
        EntryText: Text;
        Found: Boolean;
    begin
        Contract := MessageType;
        Contract.GetErrors(Errors);
        foreach Entry in Errors do begin
            Entry.WriteTo(EntryText);
            if TextOf(Entry.AsObject(), 'code') = 'InvalidParameter' then
                Found := Found or EntryText.Contains('quantityToAssemble is 0 or below');
        end;
        Assert.IsTrue(Found, 'The errors chapter lists the refusal of 0 or below.');
    end;

    /// <summary>
    /// Returns the help text of the quantityToAssemble parameter of a message type.
    /// </summary>
    /// <param name="MessageType">The message type.</param>
    /// <returns>The whole parameter entry as JSON text.</returns>
    internal procedure QuantityParameterHelp(MessageType: Enum "Message Type ori") EntryText: Text
    var
        Contract: Interface "Msg Contract ori";
        Parameters: JsonArray;
        Entry: JsonToken;
    begin
        Contract := MessageType;
        Contract.GetParameters(Parameters);
        foreach Entry in Parameters do begin
            Entry.WriteTo(EntryText);
            if TextOf(Entry.AsObject(), 'name') = 'quantityToAssemble' then
                exit(EntryText);
        end;
        exit('');
    end;

    local procedure TextOf(Object: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        if not Object.Get(Name, Token) then
            exit('');
        exit(Token.AsValue().AsText());
    end;

    /// <summary>
    /// Dispatches an Assembly Order message through the public dispatcher and returns the parsed
    /// response JSON.
    /// </summary>
    /// <param name="MessageType">The message type to dispatch.</param>
    /// <param name="RequestJson">The request JSON payload.</param>
    /// <param name="ResponseJson">Receives the parsed response JSON.</param>
    internal procedure ProcessMessage(MessageType: Enum "Message Type ori"; RequestJson: JsonObject; var ResponseJson: JsonObject)
    begin
        ProcessMessage(MessageType, '', RequestJson, ResponseJson);
    end;

    /// <summary>
    /// Dispatches a Bifrost message with a subject through the public dispatcher.
    /// The subject is the document number when the message type reads it from there.
    /// </summary>
    /// <param name="MessageType">The message type to dispatch.</param>
    /// <param name="Subject">Document number or other subject. Pass empty when the request JSON identifies the record.</param>
    /// <param name="RequestJson">The request JSON payload.</param>
    /// <param name="ResponseJson">Receives the parsed response JSON.</param>
    internal procedure ProcessMessage(MessageType: Enum "Message Type ori"; Subject: Text[250]; RequestJson: JsonObject; var ResponseJson: JsonObject)
    var
        Dispatcher: Codeunit "Dispatcher ori";
        InventoryLibrary: Codeunit "Inventory Test Library ori";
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
            GlobalLanguage(),
            MessageId,
            ResponseContent,
            ResponseContentType,
            ResponseTime);
        if ResponseContent.Length() > 0 then begin
            ResponseContent.GetSubText(ResponseText, 1);
            ResponseJson.ReadFrom(ResponseText);
        end;
    end;
}
