namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Item.Attribute;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;

/// <summary>A selection that cannot be read is refused instead of answering for, or writing to, other items (#335).</summary>
codeunit 97920 "Inv Item Selection Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Inventory Test Library ori";

    [Test]
    procedure MalformedKey_EveryTypeAndKey_IsRefused()
    var
        MessageType: Enum "Message Type ori";
        BadValue: JsonToken;
        BadValues: JsonArray;
        Request: JsonObject;
        KeyName: Text;
    begin
        // #335 AC1, AC2.
        Initialize();
        BadValues.ReadFrom('["abc", 123, true, {"a":1}, ["x"], "00000000-0000-0000-0000-000000000000"]');
        foreach MessageType in Types() do
            foreach KeyName in Keys() do
                foreach BadValue in BadValues do begin
                    Request := BaseRequest(MessageType);
                    Request.Add(KeyName, BadValue.Clone());
                    AssertRefused(Library.ExecuteType(MessageType, '', Request, false), 'InvalidParameterFormat', KeyName, Format(MessageType) + ' ' + KeyName);
                end;
    end;

    [Test]
    procedure MalformedKey_TwoKeys_NamesTheFirst()
    var
        Request: JsonObject;
    begin
        // #335 ruling 5.
        Initialize();
        Request.Add('recordSystemId', 'def');
        Request.Add('id', 123);
        AssertRefused(Library.ExecuteType("Message Type ori"::"Inventory.Cost.Get", '', Request, false), 'InvalidParameterFormat', 'id', 'first in order');
    end;

    [Test]
    procedure WriteTypes_Refused_ChangeNothing()
    var
        Item: Record Item;
        MessageType: Enum "Message Type ori";
        Request: JsonObject;
        Before: Text;
        WriteTypes: List of [Enum "Message Type ori"];
    begin
        // #335 AC3: malformed and missing selection.
        Initialize();
        Library.EnsureInventoryItem(Item);
        WriteTypes.Add("Message Type ori"::"Inventory.Attribute.Create");
        WriteTypes.Add("Message Type ori"::"Inventory.Attribute.Update");
        WriteTypes.Add("Message Type ori"::"Inventory.Cost.Update");
        WriteTypes.Add("Message Type ori"::"Inventory.Price.Update");
        foreach MessageType in WriteTypes do begin
            Before := Snapshot();
            Request := BaseRequest(MessageType);
            Request.Add('systemId', 'abc');
            AssertRefused(Library.ExecuteType(MessageType, '', Request, false), 'InvalidParameterFormat', 'systemId', Format(MessageType));
            Assert.AreEqual(Before, Snapshot(), 'A refused write changes nothing: ' + Format(MessageType));
        end;
    end;

    [Test]
    procedure NoSelection_NullAndEmpty_CountAsNotSent()
    var
        MessageType: Enum "Message Type ori";
        Request: JsonObject;
        Before: Text;
        NullValue: JsonValue;
        Required: List of [Enum "Message Type ori"];
    begin
        // #335 rulings 1 and 4.
        Initialize();
        NullValue.SetValueToNull();
        Required := Types();
        Required.Remove("Message Type ori"::"Inventory.AgedInventory.Get");
        Required.Remove("Message Type ori"::"Inventory.Attribute.Get");
        Required.Remove("Message Type ori"::"Inventory.Price.Update");
        foreach MessageType in Required do begin
            Before := Snapshot();
            Request := BaseRequest(MessageType);
            AssertRefused(Library.ExecuteType(MessageType, '', Request, false), 'MissingParameter', 'itemNo', 'nothing sent ' + Format(MessageType));
            Request := BaseRequest(MessageType);
            Request.Add('itemId', NullValue);
            Request.Add('tableView', '');
            AssertRefused(Library.ExecuteType(MessageType, '', Request, false), 'MissingParameter', 'itemNo', 'null ' + Format(MessageType));
            Assert.AreEqual(Before, Snapshot(), 'Nothing written without a selection: ' + Format(MessageType));
        end;
    end;

    [Test]
    procedure ValidSelection_StillSelectsTheSameItem()
    var
        Item: Record Item;
        Request: JsonObject;
        KeyName: Text;
    begin
        // #335 AC5: each key, itemNo, subject, tableView, and a malformed key beside a valid one.
        Initialize();
        Library.EnsureInventoryItem(Item);
        foreach KeyName in Keys() do begin
            Clear(Request);
            Request.Add(KeyName, Format(Item.SystemId, 0, 4));
            AssertSelects(Item, '', Request);
        end;
        Clear(Request);
        Request.Add('itemNo', Item."No.");
        AssertSelects(Item, '', Request);
        Request.Add('systemId', 'abc');
        AssertSelects(Item, '', Request);
        Clear(Request);
        Request.Add('itemId', 'abc');
        AssertSelects(Item, Item."No.", Request);
        Request.Add('id', Format(Item.SystemId, 0, 4));
        AssertSelects(Item, '', Request);
        Clear(Request);
        // Built by hand: GetView writes translated field names, or field numbers, and neither is accepted.
        Request.Add('tableView', 'WHERE(No.=FILTER(' + Item."No." + '))');
        Request.Add('recordSystemId', 123);
        AssertSelects(Item, '', Request);
    end;

    [Test]
    procedure NonTextKey_BesideItemNo_EveryType_IsNotRead()
    var
        Item: Record Item;
        MessageType: Enum "Message Type ori";
        BadValue: JsonToken;
        BadValues: JsonArray;
        Request: JsonObject;
        Expected: Text;
        KeyName: Text;
    begin
        // #335 ruling 5: each non-text shape beside a valid itemNo answers as itemNo alone does.
        Initialize();
        Library.EnsureInventoryItem(Item);
        BadValues.ReadFrom('[123, true, {"a":1}, ["x"]]');
        foreach MessageType in Types() do begin
            Request := BaseRequest(MessageType);
            Request.Add('itemNo', Item."No.");
            Expected := Outcome(Library.ExecuteType(MessageType, '', Request, false));
            if MessageType = "Message Type ori"::"Inventory.Price.Update" then
                Assert.AreEqual('Success||', Expected, 'itemNo alone updates the price.');
            foreach KeyName in Keys() do
                foreach BadValue in BadValues do begin
                    Request := BaseRequest(MessageType);
                    Request.Add('itemNo', Item."No.");
                    Request.Add(KeyName, BadValue.Clone());
                    Assert.AreEqual(Expected, Outcome(Library.ExecuteType(MessageType, '', Request, false)), Format(MessageType) + ' ' + KeyName);
                end;
        end;
    end;

    [Test]
    procedure UnknownGuidAndWrongView_RefusedAsBefore()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        // #335 AC5.
        Initialize();
        Request.Add('systemId', Format(CreateGuid(), 0, 4));
        Response := Library.ExecuteType("Message Type ori"::"Inventory.Cost.Get", '', Request, false);
        Assert.AreEqual('RecordNotFound', TextOf(Response, 'code'), 'Unknown GUID.');
        Clear(Request);
        Request.Add('tableView', 'WHERE(No Such Field=CONST(1))');
        Response := Library.ExecuteType("Message Type ori"::"Inventory.Cost.Get", '', Request, false);
        Assert.AreEqual('Error', TextOf(Response, 'status'), 'Wrong tableView.');
    end;

    [Test]
    procedure ReadTypes_NullKey_StillReadAllItems()
    var
        Item: Record Item;
        Request: JsonObject;
        NullValue: JsonValue;
    begin
        // #335 ruling 4.
        Initialize();
        Library.EnsureInventoryItem(Item);
        NullValue.SetValueToNull();
        Request.Add('itemId', NullValue);
        Request.Add('tableView', '');
        Library.AssertStatus(Library.ExecuteType("Message Type ori"::"Inventory.AgedInventory.Get", '', Request, false), 'Success');
        Library.AssertStatus(Library.ExecuteType("Message Type ori"::"Inventory.Attribute.Get", '', Request, false), 'Success');
    end;

    [Test]
    procedure AttributeFilters_Unreadable_AreRefused()
    var
        Item: Record Item;
    begin
        // #335 AC4.
        Initialize();
        Library.EnsureInventoryItem(Item);
        AssertFilter(Item, '{"attributeNames":123}', 'attributeNames');
        AssertFilter(Item, '{"attributeNames":""}', 'attributeNames');
        AssertFilter(Item, '{"attributeNames":{"a":1}}', 'attributeNames');
        AssertFilter(Item, '{"attributeNames":["Colour"," "]}', 'attributeNames[2]');
        AssertFilter(Item, '{"attributeNames":[5]}', 'attributeNames[1]');
        AssertFilter(Item, '{"attributeIds":"1"}', 'attributeIds');
        AssertFilter(Item, '{"attributeIds":[1,"2"]}', 'attributeIds[2]');
        AssertFilter(Item, '{"attributeIds":[1.5]}', 'attributeIds[1]');
        AssertFilter(Item, '{"attributeNames":[],"attributeIds":[true]}', 'attributeIds[1]');
    end;

    [Test]
    procedure AttributeFilters_ReadableOrUnused_Succeed()
    var
        Item: Record Item;
        Request: JsonObject;
        Requests: List of [Text];
        RequestText: Text;
    begin
        // #335 rulings 6: null and [] are no filter; attributeNames wins and attributeIds is then not checked.
        Initialize();
        Library.EnsureInventoryItem(Item);
        Requests.Add('{"attributeNames":null,"attributeIds":[]}');
        Requests.Add('{"attributeNames":["No such attribute"],"attributeIds":"abc"}');
        Requests.Add('{"attributeNames":["No such attribute"],"attributeIds":["abc"]}');
        Requests.Add('{"attributeNames":["No such attribute"],"attributeIds":[null,true,1.5,2147483648,{},[]]}');
        Requests.Add('{"attributeNames":[],"attributeIds":[2147483647]}');
        Requests.Add('{"attributeIds":[2147483647]}');
        foreach RequestText in Requests do begin
            Clear(Request);
            Request.ReadFrom(RequestText);
            Library.AssertStatus(Library.ExecuteType("Message Type ori"::"Inventory.Attribute.Get", Item."No.", Request, false), 'Success');
        end;
    end;

    [Test]
    procedure Refusal_BothLanguages_SameCodeAndParameter()
    var
        Request: JsonObject;
        English: JsonObject;
        Icelandic: JsonObject;
        Language: Integer;
    begin
        // #335 AC6.
        Initialize();
        Language := GlobalLanguage();
        Request.Add('itemId', 'abc');
        GlobalLanguage(1033);
        English := Library.ExecuteType("Message Type ori"::"Inventory.Cost.Get", '', Request, false);
        GlobalLanguage(1039);
        Icelandic := Library.ExecuteType("Message Type ori"::"Inventory.Cost.Get", '', Request, false);
        GlobalLanguage(Language);
        AssertRefused(English, 'InvalidParameterFormat', 'itemId', '1033');
        AssertRefused(Icelandic, 'InvalidParameterFormat', 'itemId', '1039');
    end;

    [Test]
    [TestPermissions(TestPermissions::NonRestrictive)]
    procedure MalformedKey_RestrictedReader_IsRefused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        CostRead: Codeunit "Inventory Cost Read ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Request: JsonObject;
    begin
        // #335 AC1 under a read-only permission set.
        LowerPermissions.SetOutsideO365Scope();
        Initialize();
        Request.Add('itemId', 'abc');
        TempArgument.Init();
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
        LowerPermissions.SetOutsideO365Scope();
        LowerPermissions.SetExactPermissionSet('Inv Cost Read Test');
        CostRead.ReadCosts(TempArgument);
        LowerPermissions.SetOutsideO365Scope();
        AssertRefused(TempArgument.GetResponseJson(), 'InvalidParameterFormat', 'itemId', 'restricted');
    end;

    local procedure Initialize()
    begin
        Library.Initialize();
        Library.EnableCosting();
        Library.EnableItemPrice();
    end;

    local procedure Types() MessageTypes: List of [Enum "Message Type ori"]
    begin
        MessageTypes.Add("Message Type ori"::"Inventory.AgedInventory.Get");
        MessageTypes.Add("Message Type ori"::"Inventory.Cost.Get");
        MessageTypes.Add("Message Type ori"::"Inventory.Cost.Update");
        MessageTypes.Add("Message Type ori"::"Inventory.Price.Update");
        MessageTypes.Add("Message Type ori"::"Inventory.Attribute.Get");
        MessageTypes.Add("Message Type ori"::"Inventory.Attribute.Create");
        MessageTypes.Add("Message Type ori"::"Inventory.Attribute.Update");
        MessageTypes.Add("Message Type ori"::"Inventory.Tracking.Get");
        MessageTypes.Add("Message Type ori"::"Inventory.TrackingInfo.Get");
        MessageTypes.Add("Message Type ori"::"Inventory.TrackingAvailability.Get");
    end;

    local procedure Keys() KeyNames: List of [Text]
    begin
        KeyNames.Add('itemId');
        KeyNames.Add('id');
        KeyNames.Add('systemId');
        KeyNames.Add('recordSystemId');
    end;

    /// <summary>The other values each type needs, so that only the selection is wrong.</summary>
    local procedure BaseRequest(MessageType: Enum "Message Type ori") Request: JsonObject
    begin
        case MessageType of
            "Message Type ori"::"Inventory.Cost.Update":
                Request.Add('unitCost', 987654);
            "Message Type ori"::"Inventory.Price.Update":
                Request.Add('unitPrice', 987654);
            "Message Type ori"::"Inventory.Attribute.Create",
            "Message Type ori"::"Inventory.Attribute.Update":
                Request.ReadFrom('{"attributes":[{"name":"No such attribute","value":"x"}]}');
            "Message Type ori"::"Inventory.TrackingInfo.Get":
                Request.Add('lotNo', 'LOT335');
        end;
    end;

    local procedure Snapshot(): Text
    var
        Item: Record Item;
        Mapping: Record "Item Attribute Value Mapping";
        Costs: Decimal;
        Prices: Decimal;
    begin
        if Item.FindSet() then
            repeat
                Costs += Item."Unit Cost";
                Prices += Item."Unit Price";
            until Item.Next() = 0;
        Mapping.SetRange("Table ID", Database::Item);
        exit(StrSubstNo('%1|%2|%3', Costs, Prices, Mapping.Count()));
    end;

    local procedure AssertSelects(Item: Record Item; Subject: Text[250]; Request: JsonObject)
    var
        Response: JsonObject;
        Items: JsonToken;
        Row: JsonToken;
        RequestText: Text;
        ResponseText: Text;
    begin
        Response := Library.ExecuteType("Message Type ori"::"Inventory.Cost.Get", Subject, Request, false);
        Request.WriteTo(RequestText);
        Response.WriteTo(ResponseText);
        Assert.AreEqual('Success', TextOf(Response, 'status'), RequestText + ' ' + ResponseText);
        Response.Get('items', Items);
        Assert.AreEqual(1, Items.AsArray().Count(), 'Exactly one item is selected.');
        Items.AsArray().Get(0, Row);
        Assert.AreEqual(Item."No.", TextOf(Row.AsObject(), 'itemNo'), 'The named item is selected.');
    end;

    local procedure AssertFilter(Item: Record Item; RequestText: Text; Parameter: Text)
    var
        Request: JsonObject;
    begin
        Request.ReadFrom(RequestText);
        AssertRefused(Library.ExecuteType("Message Type ori"::"Inventory.Attribute.Get", Item."No.", Request, false), 'InvalidParameterFormat', Parameter, RequestText);
    end;

    local procedure AssertRefused(Response: JsonObject; Code: Text; Parameter: Text; Context: Text)
    begin
        Assert.AreEqual('Error', TextOf(Response, 'status'), Context);
        Assert.AreEqual(Code, TextOf(Response, 'code'), Context);
        Assert.AreEqual(Parameter, TextOf(Response, 'parameter'), Context);
        Assert.IsFalse(Response.Contains('items'), 'A refusal returns no items: ' + Context);
    end;

    local procedure Outcome(Response: JsonObject): Text
    begin
        exit(StrSubstNo('%1|%2|%3', TextOf(Response, 'status'), TextOf(Response, 'code'), TextOf(Response, 'parameter')));
    end;

    local procedure TextOf(Object: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        if not Object.Get(Name, Token) then
            exit('');
        exit(Token.AsValue().AsText());
    end;
}
