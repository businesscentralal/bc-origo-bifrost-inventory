namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Assembly.Document;
using Microsoft.Assembly.Setup;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Item.Attribute;
using Microsoft.Inventory.Item.Catalog;
using Microsoft.Inventory.Location;
using Microsoft.Warehouse.Structure;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;

/// <summary>Refusals name the parameter, the value received, what was expected and the next step (#337).</summary>
codeunit 97922 "Inv. 337 Refusal Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Helper: Codeunit "Assembly Order Test Helper";
        Library: Codeunit "Inventory Test Library ori";
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryWarehouse: Codeunit "Library - Warehouse";
        LocationViewTok: Label 'WHERE(No.=CONST(%1),Location Filter=CONST(BLUE))', Comment = '%1 = item number', Locked = true;

    [Test]
    procedure AC1_AttributeGet_IncludeUnassigned_IsRefused()
    var
        Item: Record Item;
        Bad: JsonToken;
        BadValues: JsonArray;
        Request: JsonObject;
        Received: Text;
    begin
        Library.Initialize();
        CreateItem(Item);
        BadValues.ReadFrom('["maybe", {"a":1}, [true]]');
        foreach Bad in BadValues do begin
            Clear(Request);
            Request.Add('itemNo', Item."No.");
            Request.Add('includeUnassigned', Bad);
            Bad.WriteTo(Received);
            if Bad.IsValue() then
                Received := Bad.AsValue().AsText();
            AssertRefused("Message Type ori"::"Inventory.Attribute.Get", Request, 'InvalidParameterFormat', 'includeUnassigned', Received);
        end;
    end;

    [Test]
    procedure AC1_AttributeGet_IncludeUnassigned_AcceptedValues()
    var
        Item: Record Item;
        ItemAttribute: Record "Item Attribute";
        ValueA, ValueB : Record "Item Attribute Value";
    begin
        // null and "" count as not sent; true, false and "true" answer as before.
        Library.Initialize();
        CreateItem(Item);
        Library.CreateOptionAttribute('I337', ItemAttribute, ValueA, ValueB);
        Assert.AreEqual(0, AttributeCount(Item, 'null'), 'null');
        Assert.AreEqual(0, AttributeCount(Item, '""'), 'empty text');
        Assert.AreEqual(0, AttributeCount(Item, 'false'), 'false');
        Assert.AreNotEqual(0, AttributeCount(Item, 'true'), 'true');
        Assert.AreNotEqual(0, AttributeCount(Item, '"true"'), 'text true');
    end;

    [Test]
    procedure AC2_AssemblyCreate_UnknownValues_LeaveNoOrder()
    var
        ParentItem, ComponentItem : Record Item;
        Location: Record Location;
        Create: Enum "Message Type ori";
        Request: JsonObject;
    begin
        Create := "Message Type ori"::"Inventory.AssemblyOrder.Create";
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        LibraryWarehouse.CreateLocationWithInventoryPostingSetup(Location);

        Request := CreateRequest(ParentItem);
        Request.Add('locationCode', Location.Code);
        Request.Add('binCode', 'NOBIN');
        AssertRefused(Create, Request, 'RecordNotFound', 'binCode', 'NOBIN');
        Request := CreateRequest(ParentItem);
        Request.Add('variantCode', 'NOVAR');
        AssertRefused(Create, Request, 'RecordNotFound', 'variantCode', 'NOVAR');
        Request := CreateRequest(ParentItem);
        Request.Add('unitOfMeasureCode', 'NOUOM');
        AssertRefused(Create, Request, 'RecordNotFound', 'unitOfMeasureCode', 'NOUOM');
        Request := CreateRequest(ParentItem);
        Request.Add('quantityToAssemble', 4.5);
        AssertRefused(Create, Request, 'InvalidParameter', 'quantityToAssemble', '4.5');

        Assert.AreEqual(0, OrderCount(ParentItem), 'A refused call leaves no order.');
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure AC2_AssemblyCreate_DefaultLocation_DecidesTheBin()
    var
        ParentItem, ComponentItem : Record Item;
        Location: Record Location;
        Bin: Record Bin;
        AssemblySetup: Record "Assembly Setup";
        PreviousLocation: Code[10];
        Request, Response : JsonObject;
    begin
        // [GIVEN] No locationCode in the request, and a default location with one bin
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        LibraryWarehouse.CreateLocationWMS(Location, true, false, false, false, false);
        LibraryWarehouse.CreateBin(Bin, Location.Code, 'I337', '', '');
        AssemblySetup.Get();
        PreviousLocation := AssemblySetup."Default Location for Orders";
        SetDefaultLocation('');
        // [WHEN] [THEN] Without any location no bin can be used
        Request := CreateRequest(ParentItem);
        Request.Add('binCode', Bin.Code);
        AssertRefused("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, 'RecordNotFound', 'binCode', Bin.Code);
        // [WHEN] [THEN] An unknown bin is refused for the default location
        SetDefaultLocation(Location.Code);
        Request.Replace('binCode', 'NOBIN');
        Response := AssertRefused("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, 'RecordNotFound', 'binCode', 'NOBIN');
        Assert.IsTrue(TextOf(Response, 'error').Contains(Location.Code), 'The refusal names the default location.');
        Assert.AreEqual(0, OrderCount(ParentItem), 'A refused call leaves no order.');
        // [WHEN] [THEN] A bin of the default location is used, also with the whole quantity to assemble
        Request.Replace('binCode', Bin.Code);
        Request.Add('quantityToAssemble', 4);
        Clear(Response);
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, Response);
        SetDefaultLocation(PreviousLocation);
        Library.AssertStatus(Response, 'Success');
        Assert.AreEqual(Location.Code, TextOf(Response, 'locationCode'), 'Business Central uses the location that was checked.');
        Assert.AreEqual(Bin.Code, TextOf(Response, 'binCode'), 'bin');
    end;

    [Test]
    procedure AC2_AssemblyCreate_SeveralProblems_AreReportedTogether()
    var
        ParentItem, ComponentItem : Record Item;
        Request, Response : JsonObject;
        Errors: JsonToken;
    begin
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        Request := CreateRequest(ParentItem);
        Request.Add('variantCode', 'NOVAR');
        Request.Add('quantityToAssemble', 5);
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, Response);
        Assert.AreEqual('MultipleErrors', TextOf(Response, 'code'), 'code');
        Response.Get('errors', Errors);
        Assert.AreEqual(2, Errors.AsArray().Count(), 'Both problems are listed.');
        Assert.AreEqual(0, OrderCount(ParentItem), 'A refused call leaves no order.');
    end;

    [Test]
    procedure AC2_AssemblyCreate_RestrictedCaller_IsRefused()
    var
        ParentItem, ComponentItem : Record Item;
        Location: Record Location;
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Request, Response : JsonObject;
    begin
        // A caller with Bifrost Full Access and the native business user permissions, not SUPER.
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        LibraryWarehouse.CreateLocationWithInventoryPostingSetup(Location);
        Request := CreateRequest(ParentItem);
        Request.Add('locationCode', Location.Code);
        Request.Add('binCode', 'NOBIN');
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('D365 BUS FULL ACCESS');
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, Response);
        LowerPermissions.SetOutsideO365Scope();
        Assert.AreEqual('RecordNotFound', TextOf(Response, 'code'), 'code');
        Assert.AreEqual('binCode', TextOf(Response, 'parameter'), 'parameter');
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure AC3_PostAndPreview_QuantityAboveRemaining_IsRefused()
    var
        ParentItem, ComponentItem : Record Item;
        Header: Record "Assembly Header";
        MessageType: Enum "Message Type ori";
        Types: List of [Enum "Message Type ori"];
        Request, Response : JsonObject;
    begin
        // [GIVEN] An order for 4 with one piece already assembled
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        Helper.CreateAssemblyOrder(Header, ParentItem."No.", 4);
        Header."Assembled Quantity" := 1;
        Header."Remaining Quantity" := 3;
        Header."Quantity to Assemble" := 2;
        Header.Modify();
        Types.Add("Message Type ori"::"Inventory.AssemblyOrder.Post");
        Types.Add("Message Type ori"::"Inventory.AssemblyOrder.PreviewPost");
        // [WHEN] [THEN] Post and PreviewPost give the same refusal, against the remaining quantity
        Request.Add('documentNo', Header."No.");
        Request.Add('quantityToAssemble', 99);
        foreach MessageType in Types do begin
            Response := AssertRefused(MessageType, Request, 'InvalidParameter', 'quantityToAssemble', '99');
            Assert.IsTrue(TextOf(Response, 'expected').Contains('3'), 'expected names the remaining quantity.');
        end;
        Request.Replace('quantityToAssemble', 3.00001);
        AssertRefused("Message Type ori"::"Inventory.AssemblyOrder.Post", Request, 'InvalidParameter', 'quantityToAssemble', '3.00001');
        // [THEN] The order is unchanged
        Header.Get(Header."Document Type", Header."No.");
        Assert.AreEqual(2, Header."Quantity to Assemble", 'The saved quantity stays.');
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure AC3_Preview_WholeQuantity_Succeeds()
    var
        ParentItem, ComponentItem : Record Item;
        Header: Record "Assembly Header";
        Request, Response : JsonObject;
    begin
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        Helper.CreateAssemblyOrder(Header, ParentItem."No.", 4);
        Helper.CreatePositiveAdjustment(ComponentItem."No.", 100);
        Request.Add('documentNo', Header."No.");
        Request.Add('quantityToAssemble', 4);
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.PreviewPost", Request, Response);
        Library.AssertStatus(Response, 'Success');
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure AC4_RefreshLines_ReleasedOrder_NamesReopen()
    var
        ParentItem, ComponentItem : Record Item;
        Header: Record "Assembly Header";
        Request, Response : JsonObject;
        Before: Text;
    begin
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        Helper.CreateAssemblyOrder(Header, ParentItem."No.", 4);
        Header.Status := Header.Status::Released;
        Header.Modify();
        Before := OrderSnapshot(Header);
        Request.Add('documentNo', Header."No.");
        Response := AssertRefused("Message Type ori"::"Inventory.AssemblyOrder.RefreshLines", Request, 'PreconditionFailed', 'documentNo', Header."No.");
        Assert.IsTrue(TextOf(Response, 'nextStep').Contains('Inventory.AssemblyOrder.Reopen'), 'nextStep names the type that reopens the order.');
        Assert.AreEqual(Before, OrderSnapshot(Header), 'Header and lines are unchanged.');
    end;

    [Test]
    procedure AC6_ItemApplicationGet_EntryNo()
    var
        Item: Record Item;
        ApplicationGet: Enum "Message Type ori";
        Request, Response : JsonObject;
        RequestText: Text;
    begin
        Library.Initialize();
        EnableAll();
        ApplicationGet := "Message Type ori"::"Inventory.ItemApplication.Get";
        foreach RequestText in Texts('{}|{"itemLedgerEntryNo":null}|{"itemLedgerEntryNo":""}') do begin
            Request.ReadFrom(RequestText);
            AssertRefused(ApplicationGet, Request, 'MissingParameter', 'itemLedgerEntryNo', '');
        end;
        Request.ReadFrom('{"itemLedgerEntryNo":"abc"}');
        AssertRefused(ApplicationGet, Request, 'InvalidParameterFormat', 'itemLedgerEntryNo', 'abc');
        Request.ReadFrom('{"itemLedgerEntryNo":{"a":1}}');
        AssertRefused(ApplicationGet, Request, 'InvalidParameterFormat', 'itemLedgerEntryNo', '{"a":1}');
        // "12" is read as a number, as before: the refusal is about the record.
        Request.ReadFrom('{"itemLedgerEntryNo":"2147483000"}');
        AssertRefused(ApplicationGet, Request, 'RecordNotFound', 'itemLedgerEntryNo', '2147483000');
        // null beside itemNo selects by item.
        CreateItem(Item);
        Request.ReadFrom('{"itemLedgerEntryNo":null}');
        Request.Add('itemNo', Item."No.");
        Response := Library.ExecuteType(ApplicationGet, '', Request, false);
        Library.AssertStatus(Response, 'Success');
    end;

    [Test]
    procedure AC7_CostGet_Filters()
    var
        Item: Record Item;
        CostGet: Enum "Message Type ori";
        Request: JsonObject;
        KeyName: Text;
    begin
        Library.Initialize();
        Library.EnableCosting();
        CostGet := "Message Type ori"::"Inventory.Cost.Get";
        CreateItem(Item);
        foreach KeyName in Texts('locationFilter|variantCode') do begin
            Clear(Request);
            Request.Add('itemNo', Item."No.");
            Request.Add(KeyName, 123);
            AssertRefused(CostGet, Request, 'InvalidParameterFormat', KeyName, '123');
        end;
        Assert.AreEqual('|', CostFilters(Item, '{"locationFilter":null,"variantCode":null}'), 'null does not filter');
        Assert.AreEqual('|', CostFilters(Item, '{"locationFilter":""}'), 'an empty location filter does not filter');
        Assert.AreEqual('|''''', CostFilters(Item, '{"variantCode":""}'), 'an empty variant is the blank variant');
        Assert.AreEqual('BLUE|', CostFilters(Item, '{"locationFilter":"BLUE"}'), 'a sent filter is used');
    end;

    [Test]
    procedure AC7_CostGet_EmptyLocationFilter_KeepsTableViewFilter()
    var
        Item: Record Item;
    begin
        Library.Initialize();
        Library.EnableCosting();
        CreateItem(Item);
        Assert.AreEqual('BLUE|', CostFiltersInView(Item, '{}'), 'the view filters the location');
        Assert.AreEqual('BLUE|', CostFiltersInView(Item, '{"locationFilter":null}'), 'null keeps the location filter of the view');
        Assert.AreEqual('BLUE|', CostFiltersInView(Item, '{"locationFilter":""}'), 'an empty location filter keeps the location filter of the view');
        Assert.AreEqual('RED|', CostFiltersInView(Item, '{"locationFilter":"RED"}'), 'a sent filter replaces the location filter of the view');
        Assert.AreEqual('BLUE|''''', CostFiltersInView(Item, '{"variantCode":""}'), 'an empty variant is the blank variant');
    end;

    [Test]
    procedure AC8_ItemReferenceSet_EveryRefusal()
    var
        Item, OtherItem : Record Item;
        ItemReference: Record "Item Reference";
        Request: JsonObject;
        Response: JsonObject;
        LongText: Text;
        BeforeCount: Integer;
    begin
        Library.Initialize();
        EnableAll();
        CreateItem(Item);
        CreateItem(OtherItem);
        CreateReference(ItemReference, OtherItem, CopyStr('R' + OtherItem."No.", 1, 50));
        BeforeCount := ItemReference.Count();
        LongText := PadStr('', 51, 'x');

        Response := RefuseSet(Item, 'itemNo', 'NOSUCH', 'RecordNotFound', 'itemNo', 'NOSUCH');
        Assert.IsTrue(TextOf(Response, 'error').Contains('NOSUCH'), 'The text names the item.');
        RefuseSet(Item, 'variantCode', 'NOVAR', 'RecordNotFound', 'variantCode', 'NOVAR');
        RefuseSet(Item, 'unitOfMeasure', 'NOUOM', 'RecordNotFound', 'unitOfMeasure', 'NOUOM');
        RefuseSet(Item, 'referenceType', 'fish', 'InvalidParameter', 'referenceType', 'fish');
        RefuseSet(Item, 'referenceType', 'vendor', 'MissingParameter', 'referenceTypeNo', '');
        RefuseSet(Item, 'referenceTypeNo', 'X1', 'InvalidParameter', 'referenceTypeNo', 'X1');
        RefuseSet(Item, 'referenceNo', LongText, 'InvalidParameter', 'referenceNo', LongText);
        RefuseSet(Item, 'referenceNo', ItemReference."Reference No.", 'ConflictingIdentifiers', 'referenceNo', ItemReference."Reference No.");
        RefuseSet(Item, 'referenceNo', '', 'MissingParameter', 'referenceNo', '');
        RefuseSet(Item, 'startingDate', '2026-13-01', 'InvalidParameterFormat', 'startingDate', '2026-13-01');
        RefuseSet(Item, 'colour', 'red', 'UnknownParameter', 'colour', 'red');
        Request := SetRequest(Item);
        Request.Add('description', 7);
        AssertRefused("Message Type ori"::"Inventory.ItemReference.Set", Request, 'InvalidParameterFormat', 'description', '7');
        Request := SetRequest(Item);
        Request.Replace('referenceType', 'customer');
        Request.Add('referenceTypeNo', 'NOCUST');
        AssertRefused("Message Type ori"::"Inventory.ItemReference.Set", Request, 'RecordNotFound', 'referenceTypeNo', 'NOCUST');
        Request.Replace('referenceType', 'vendor');
        AssertRefused("Message Type ori"::"Inventory.ItemReference.Set", Request, 'RecordNotFound', 'referenceTypeNo', 'NOCUST');
        Request := SetRequest(Item);
        Request.Add('startingDate', '2026-12-02');
        Request.Add('endingDate', '2026-12-01');
        AssertRefused("Message Type ori"::"Inventory.ItemReference.Set", Request, 'InvalidParameter', 'endingDate', '2026-12-01');

        Assert.AreEqual(BeforeCount, ItemReference.Count(), 'A refused call saves no reference.');
    end;

    [Test]
    procedure AC9_ItemReferenceResolve_ListNamesTheEntry()
    var
        Item: Record Item;
        Resolve: Enum "Message Type ori";
        Response, Request : JsonObject;
    begin
        Library.Initialize();
        EnableAll();
        Resolve := "Message Type ori"::"Inventory.ItemReference.Resolve";
        CreateItem(Item);
        // No match: the entry is the parameter, and the text gives the entry and the reference number.
        Response := RefuseEntry(Item, '{"referenceNo":"NOREF337"}', 'RecordNotFound', 'references[2]', 'NOREF337');
        Assert.IsTrue(TextOf(Response, 'error').StartsWith('references[2] (NOREF337): '), TextOf(Response, 'error'));
        Assert.IsFalse(Response.Contains('results'), 'No partial result.');
        // A wrong or missing key: the key inside the entry is the parameter.
        RefuseEntry(Item, '{}', 'MissingParameter', 'references[2].referenceNo', '');
        RefuseEntry(Item, '{"referenceNo":12}', 'InvalidParameterFormat', 'references[2].referenceNo', '12');
        RefuseEntry(Item, '{"referenceNo":"N1","referenceType":"fish"}', 'InvalidParameter', 'references[2].referenceType', 'fish');
        RefuseEntry(Item, '{"referenceNo":"N1","date":"soon"}', 'InvalidParameterFormat', 'references[2].date', 'soon');
        RefuseEntry(Item, '{"referenceNo":"N1","referenceType":"barCode","referenceTypeNo":"X1"}', 'InvalidParameter', 'references[2].referenceTypeNo', 'X1');
        RefuseEntry(Item, '{"referenceNo":"N1","colour":"red"}', 'UnknownParameter', 'references[2].colour', 'red');
        RefuseEntry(Item, '"N1"', 'InvalidParameterFormat', 'references[2]', 'N1');
        // A single call keeps parameter referenceNo and now has received.
        Request.Add('referenceNo', 'NOREF337');
        AssertRefused(Resolve, Request, 'RecordNotFound', 'referenceNo', 'NOREF337');
    end;

    [Test]
    procedure AC9_ItemReferenceResolve_AmbiguousEntry()
    var
        Item, OtherItem : Record Item;
        ItemReference: Record "Item Reference";
        ReferenceNo: Code[50];
    begin
        Library.Initialize();
        EnableAll();
        CreateItem(Item);
        CreateItem(OtherItem);
        ReferenceNo := CopyStr('A' + Item."No.", 1, 50);
        CreateReference(ItemReference, Item, ReferenceNo);
        CreateReference(ItemReference, OtherItem, ReferenceNo);
        RefuseEntry(Item, '{"referenceNo":"' + ReferenceNo + '"}', 'AmbiguousRecord', 'references[2]', ReferenceNo);
    end;

    [Test]
    procedure AC10_CostUpdate_UnknownItem_HasErrorText()
    var
        Request, Response : JsonObject;
    begin
        Library.Initialize();
        Library.EnableCosting();
        Request.Add('itemNo', 'NOSUCH');
        Request.Add('unitCost', 1);
        Response := AssertRefused("Message Type ori"::"Inventory.Cost.Update", Request, 'RecordNotFound', 'itemNo', 'NOSUCH');
        Assert.IsTrue(TextOf(Response, 'error').Contains('NOSUCH'), 'The text names the item.');
    end;

    [Test]
    procedure AC11_Help_DeclaresTheUsedCodes()
    begin
        AssertDeclares("Message Type ori"::"Inventory.Attribute.Get", 'InvalidParameterFormat', 'includeUnassigned');
        AssertDeclares("Message Type ori"::"Inventory.AssemblyOrder.Create", 'RecordNotFound', 'binCode');
        AssertDeclares("Message Type ori"::"Inventory.AssemblyOrder.Create", 'InvalidParameter', 'quantityToAssemble');
        AssertDeclares("Message Type ori"::"Inventory.AssemblyOrder.Post", 'InvalidParameter', 'quantityToAssemble');
        AssertDeclares("Message Type ori"::"Inventory.AssemblyOrder.PreviewPost", 'InvalidParameter', 'quantityToAssemble');
        AssertDeclares("Message Type ori"::"Inventory.AssemblyOrder.RefreshLines", 'PreconditionFailed', 'released');
        AssertDeclares("Message Type ori"::"Inventory.ItemCharge.Assign", 'InvalidParameter', 'still assignable');
        AssertDeclares("Message Type ori"::"Inventory.ItemApplication.Get", 'InvalidParameterFormat', 'itemLedgerEntryNo');
        AssertDeclares("Message Type ori"::"Inventory.Cost.Get", 'InvalidParameterFormat', 'locationFilter');
        AssertDeclares("Message Type ori"::"Inventory.ItemReference.Resolve", 'RecordNotFound', 'references[2]');
    end;

    local procedure AssertRefused(MessageType: Enum "Message Type ori"; Request: JsonObject; ExpectedCode: Text; ExpectedParameter: Text; ExpectedReceived: Text) English: JsonObject
    var
        Icelandic: JsonObject;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        Helper.ProcessMessage(MessageType, Request, English);
        GlobalLanguage(1039);
        Helper.ProcessMessage(MessageType, Request, Icelandic);
        GlobalLanguage(PreviousLanguage);
        AssertFields(English, ExpectedCode, ExpectedParameter, ExpectedReceived);
        AssertFields(Icelandic, ExpectedCode, ExpectedParameter, ExpectedReceived);
        Assert.AreNotEqual(TextOf(English, 'error'), TextOf(Icelandic, 'error'), 'error is translated.');
        Assert.AreNotEqual(TextOf(English, 'nextStep'), TextOf(Icelandic, 'nextStep'), 'nextStep is translated.');
    end;

    local procedure AssertFields(Response: JsonObject; ExpectedCode: Text; ExpectedParameter: Text; ExpectedReceived: Text)
    var
        Context: Text;
    begin
        Response.WriteTo(Context);
        Assert.AreEqual('Error', TextOf(Response, 'status'), Context);
        Assert.AreEqual(ExpectedCode, TextOf(Response, 'code'), Context);
        Assert.AreEqual(ExpectedParameter, TextOf(Response, 'parameter'), Context);
        Assert.AreEqual(ExpectedReceived, TextOf(Response, 'received'), Context);
        Assert.AreNotEqual('', TextOf(Response, 'error'), Context);
        Assert.AreNotEqual('', TextOf(Response, 'expected'), Context);
        Assert.AreNotEqual('', TextOf(Response, 'nextStep'), Context);
    end;

    local procedure AssertDeclares(MessageType: Enum "Message Type ori"; ExpectedCode: Text; WhenPart: Text)
    var
        Contract: Interface "Msg Contract ori";
        Errors: JsonArray;
        Entry: JsonToken;
        EntryText: Text;
    begin
        Contract := MessageType;
        Contract.GetErrors(Errors);
        foreach Entry in Errors do begin
            Entry.WriteTo(EntryText);
            if (TextOf(Entry.AsObject(), 'code') = ExpectedCode) and EntryText.Contains(WhenPart) then
                exit;
        end;
        Assert.Fail(Format(MessageType) + ' does not declare ' + ExpectedCode + ' for ' + WhenPart);
    end;

    local procedure RefuseSet(Item: Record Item; KeyName: Text; Value: Text; ExpectedCode: Text; ExpectedParameter: Text; ExpectedReceived: Text): JsonObject
    var
        Request: JsonObject;
    begin
        Request := SetRequest(Item);
        if Request.Contains(KeyName) then
            Request.Replace(KeyName, Value)
        else
            Request.Add(KeyName, Value);
        exit(AssertRefused("Message Type ori"::"Inventory.ItemReference.Set", Request, ExpectedCode, ExpectedParameter, ExpectedReceived));
    end;

    local procedure RefuseEntry(Item: Record Item; EntryText: Text; ExpectedCode: Text; ExpectedParameter: Text; ExpectedReceived: Text): JsonObject
    var
        Request: JsonObject;
    begin
        Request.ReadFrom('{"references":[{"referenceNo":"' + Item."No." + '"},' + EntryText + ']}');
        exit(AssertRefused("Message Type ori"::"Inventory.ItemReference.Resolve", Request, ExpectedCode, ExpectedParameter, ExpectedReceived));
    end;

    local procedure SetRequest(Item: Record Item) Request: JsonObject
    begin
        Request.Add('itemNo', Item."No.");
        Request.Add('referenceType', 'barCode');
        Request.Add('referenceNo', 'N' + Item."No.");
    end;

    local procedure CreateRequest(Item: Record Item) Request: JsonObject
    begin
        Request.Add('itemNo', Item."No.");
        Request.Add('quantity', 4);
    end;

    local procedure CreateItem(var Item: Record Item)
    begin
        LibraryInventory.CreateItem(Item);
    end;

    local procedure CreateReference(var ItemReference: Record "Item Reference"; Item: Record Item; ReferenceNo: Code[50])
    begin
        ItemReference.Init();
        ItemReference."Item No." := Item."No.";
        ItemReference."Unit of Measure" := Item."Base Unit of Measure";
        ItemReference."Reference Type" := ItemReference."Reference Type"::"Bar Code";
        ItemReference."Reference No." := ReferenceNo;
        ItemReference.Insert();
    end;

    local procedure EnableAll()
    var
        InventorySetup: Record "Inventory Setup ori";
    begin
        InventorySetup.InsertIfNotExists();
        InventorySetup."Item Reference" := true;
        InventorySetup."Item Application" := true;
        InventorySetup.Modify(true);
    end;

    local procedure SetDefaultLocation(LocationCode: Code[10])
    var
        AssemblySetup: Record "Assembly Setup";
    begin
        AssemblySetup.Get();
        AssemblySetup."Default Location for Orders" := LocationCode;
        AssemblySetup.Modify();
    end;

    local procedure OrderCount(Item: Record Item): Integer
    var
        Header: Record "Assembly Header";
    begin
        // A header that was inserted before the refusal could still have a blank item.
        Header.SetFilter("Item No.", '%1|%2', Item."No.", '');
        Header.SetFilter(SystemCreatedAt, '>=%1', Item.SystemCreatedAt);
        exit(Header.Count());
    end;

    local procedure OrderSnapshot(Header: Record "Assembly Header"): Text
    var
        Line: Record "Assembly Line";
        Result: TextBuilder;
    begin
        Header.Get(Header."Document Type", Header."No.");
        Result.Append(StrSubstNo('%1/%2/%3/%4', Header.SystemModifiedAt, Header.Status, Header.Quantity, Header."Quantity to Assemble"));
        Line.SetRange("Document Type", Header."Document Type");
        Line.SetRange("Document No.", Header."No.");
        if Line.FindSet() then
            repeat
                Result.Append(StrSubstNo('|%1/%2/%3/%4', Line.SystemId, Line.SystemModifiedAt, Line."No.", Line.Quantity));
            until Line.Next() = 0;
        exit(Result.ToText());
    end;

    local procedure AttributeCount(Item: Record Item; ValueText: Text): Integer
    var
        Request, Response : JsonObject;
        Token: JsonToken;
    begin
        Request.ReadFrom('{"includeUnassigned":' + ValueText + '}');
        Request.Add('itemNo', Item."No.");
        Response := Library.ExecuteType("Message Type ori"::"Inventory.Attribute.Get", '', Request, false);
        Library.AssertStatus(Response, 'Success');
        Assert.IsTrue(Response.SelectToken('items[0].attributes', Token), 'attributes');
        exit(Token.AsArray().Count());
    end;

    local procedure CostFilters(Item: Record Item; RequestText: Text): Text
    var
        Request, Response : JsonObject;
    begin
        Request.ReadFrom(RequestText);
        Request.Add('itemNo', Item."No.");
        Response := Library.ExecuteType("Message Type ori"::"Inventory.Cost.Get", '', Request, false);
        Library.AssertStatus(Response, 'Success');
        exit(TextOf(Response, 'locationFilter') + '|' + TextOf(Response, 'variantFilter'));
    end;

    local procedure CostFiltersInView(Item: Record Item; RequestText: Text): Text
    var
        Request, Response : JsonObject;
    begin
        Request.ReadFrom(RequestText);
        Request.Add('tableView', StrSubstNo(LocationViewTok, Item."No."));
        Response := Library.ExecuteType("Message Type ori"::"Inventory.Cost.Get", '', Request, false);
        Library.AssertStatus(Response, 'Success');
        exit(TextOf(Response, 'locationFilter') + '|' + TextOf(Response, 'variantFilter'));
    end;

    local procedure Texts(Joined: Text): List of [Text]
    begin
        exit(Joined.Split('|'));
    end;

    local procedure TextOf(Object: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        if not Object.Get(Name, Token) then
            exit('');
        exit(Token.AsValue().AsText());
    end;

    [MessageHandler]
    procedure MessageHandler(Message: Text[1024])
    begin
    end;
}
