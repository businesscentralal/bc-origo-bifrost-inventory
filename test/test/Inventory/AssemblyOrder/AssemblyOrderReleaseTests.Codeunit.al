namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.Item;
using Origo.Bifrost;
using System.TestLibraries.Utilities;

/// <summary>
/// Unit tests for Inventory.AssemblyOrder.Release message type.
/// </summary>
codeunit 96910 "Assembly Order Release Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Helper: Codeunit "Assembly Order Test Helper";

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Release_OpenOrder_StatusReleased()
    var
        ParentItem, ComponentItem : Record Item;
        AssemblyHeader: Record "Assembly Header";
        RequestJson, ResponseJson : JsonObject;
        StatusToken: JsonToken;
    begin
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        Helper.CreateAssemblyOrder(AssemblyHeader, ParentItem."No.", 2);

        RequestJson.Add('documentNo', AssemblyHeader."No.");
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Release", RequestJson, ResponseJson);

        Assert.IsTrue(ResponseJson.Get('status', StatusToken), 'status missing');
        Assert.AreEqual('Success', StatusToken.AsValue().AsText(), 'Status should be Success');

        AssemblyHeader.Get(AssemblyHeader."Document Type"::Order, AssemblyHeader."No.");
        Assert.AreEqual(AssemblyHeader.Status::Released, AssemblyHeader.Status, 'Header should be Released');
    end;

    [Test]
    procedure Release_MissingIdentifier_ReturnsError()
    var
        RequestJson, ResponseJson : JsonObject;
        StatusToken: JsonToken;
    begin
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Release", RequestJson, ResponseJson);
        Assert.IsTrue(ResponseJson.Get('status', StatusToken), 'status missing');
        Assert.AreEqual('Error', StatusToken.AsValue().AsText(), 'Status should be Error');
    end;

    /// <summary>Each identifier key the help lists selects the order on its own, and also beside its own subject (#336).</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Issue336_EachIdentifierKey_SelectsTheOrder()
    var
        ParentItem, ComponentItem : Record Item;
        AssemblyHeader: Record "Assembly Header";
        KeyName: Text;
        KeyValue: Text;
    begin
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        Helper.CreateAssemblyOrder(AssemblyHeader, ParentItem."No.", 2);
        foreach KeyName in IdentifierKeys() do begin
            KeyValue := AssemblyHeader."No.";
            if KeyName in ['systemId', 'recordSystemId', 'id'] then
                KeyValue := Format(AssemblyHeader.SystemId, 0, 4);
            Assert.AreEqual('Success', StatisticsAnswer('', KeyName, KeyValue, AssemblyHeader."No."), KeyName);
            Assert.AreEqual('Success', StatisticsAnswer(AssemblyHeader."No.", KeyName, KeyValue, AssemblyHeader."No."), KeyName + ' beside subject');
        end;
    end;

    /// <summary>Every identifier sent must find the same order: an unknown one and one of another order are refused (#336).</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Issue336_EveryIdentifierSent_MustFindTheSameOrder()
    var
        ParentItem, ComponentItem : Record Item;
        AssemblyHeader, OtherHeader : Record "Assembly Header";
    begin
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        Helper.CreateAssemblyOrder(AssemblyHeader, ParentItem."No.", 2);
        Helper.CreateAssemblyOrder(OtherHeader, ParentItem."No.", 3);
        Assert.AreEqual('ConflictingIdentifiers', StatisticsAnswer(AssemblyHeader."No.", 'documentNo', OtherHeader."No.", ''), 'Two orders.');
        Assert.AreEqual('RecordNotFound', StatisticsAnswer(AssemblyHeader."No.", 'documentNo', 'NO-SUCH-ORDER-336', ''), 'Unknown number beside a good subject.');
        Assert.AreEqual('InvalidParameterFormat', StatisticsAnswer('', 'systemId', AssemblyHeader."No.", ''), 'A number as SystemId.');
        Assert.AreEqual('MissingParameter', StatisticsAnswer('', 'documentNo', '', ''), 'An empty text counts as not sent.');
    end;

    local procedure StatisticsAnswer(Subject: Text[250]; KeyName: Text; KeyValue: Text; ExpectedNo: Text): Text
    var
        RequestJson, ResponseJson : JsonObject;
        Token: JsonToken;
    begin
        RequestJson.Add(KeyName, KeyValue);
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Statistics", Subject, RequestJson, ResponseJson);
        if ResponseJson.Get('code', Token) then
            exit(Token.AsValue().AsText());
        ResponseJson.Get('documentNo', Token);
        Assert.AreEqual(ExpectedNo, Token.AsValue().AsText(), 'The order that was read.');
        ResponseJson.Get('status', Token);
        exit(Token.AsValue().AsText());
    end;

    local procedure IdentifierKeys() KeyNames: List of [Text]
    begin
        KeyNames.Add('documentNo');
        KeyNames.Add('systemId');
        KeyNames.Add('assemblyOrderNo');
        KeyNames.Add('no');
        KeyNames.Add('recordSystemId');
        KeyNames.Add('id');
    end;

    [MessageHandler]
    procedure MessageHandler(Message: Text[1024])
    begin
        // Swallow BC base-app informational messages (e.g. due-date warning on assembly lines).
    end;
}
