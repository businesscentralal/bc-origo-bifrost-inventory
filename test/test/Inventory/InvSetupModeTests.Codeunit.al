namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Item.Attribute;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Tracking;
using Microsoft.Pricing.PriceList;
using Microsoft.Purchases.Document;
using Microsoft.Sales.Document;
using Microsoft.Inventory.Item.Catalog;
using Microsoft.Sales.Customer;
using Microsoft.Purchases.Vendor;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// Setup mode for this app's protected tables (#235, #414). The #414 tests write through the real Data.Records.Set
/// with the setup window and the source approval set by RecordRef, because Foundation keeps both internal.
/// </summary>
codeunit 96929 "Inv Setup Mode Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;
    EventSubscriberInstance = Manual;

    var
        Assert: Codeunit "Library Assert";
        ConfirmReply: Boolean;
        StatusQuestionDeclined: Boolean;
        WriteGuardSaved: Boolean;
        WriteGuardBefore: Integer;
        WindowState: Option Active,Expired,ApprovedBeforeWindow,Off;
        SessionSourceTok: Label 'XINV414', Locked = true;

    [Test]
    procedure SetupTable_Restricted_WhenSetupModeOff()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Restrict: Codeunit "Inventory Setup Restrict ori";
    begin
        // [SCENARIO AC04] Inventory Setup is refused through Data.Records.Set while setup mode is off.
        Assert.IsTrue(Restrict.IsTableRestricted(Database::"Inventory Setup ori", false), 'Decision: closed when setup mode is off.');
        TempArgument.Init();
        TempArgument.Insert(true);
        Assert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(Database::"Inventory Setup ori", false), 'Foundation predicate: closed when setup mode is off.');
    end;

    [Test]
    procedure SetupTable_Open_WhenSetupModeOn()
    var
        Restrict: Codeunit "Inventory Setup Restrict ori";
    begin
        // [SCENARIO AC02/AC04] While setup mode is on, this app no longer restricts Inventory Setup.
        Assert.IsFalse(Restrict.IsTableRestricted(Database::"Inventory Setup ori", true), 'Decision: open when setup mode is on.');
    end;

    [Test]
    procedure OtherTables_NotRestrictedByThisCodeunit_InEitherMode()
    var
        Restrict: Codeunit "Inventory Setup Restrict ori";
    begin
        // [SCENARIO AC04] This codeunit only ever speaks for Inventory Setup. An unrelated table is not made restricted by it.
        Assert.IsFalse(Restrict.IsTableRestricted(Database::Item, false), 'Item off.');
        Assert.IsFalse(Restrict.IsTableRestricted(Database::Item, true), 'Item on.');
    end;

    [Test]
    procedure ProtectedTables_StayRestricted_WithSetupModeOff()
    var
        TempArgument: Record "Message Argument ori" temporary;
    begin
        // [SCENARIO #414 AC2] Outside setup mode every table this app restricts stays closed, checked through the
        // real Foundation predicate.
        TempArgument.Init();
        TempArgument.Insert(true);
        AssertClosed(TempArgument, Database::"Stockkeeping Unit");
        AssertClosed(TempArgument, Database::"Item Category");
        AssertClosed(TempArgument, Database::"Item Attribute Value Mapping");
        AssertClosed(TempArgument, Database::"Item Attribute");
        AssertClosed(TempArgument, Database::"Item Attribute Value");
        AssertClosed(TempArgument, Database::"Item Attr. Value Translation");
        AssertClosed(TempArgument, Database::"Item Variant");
        AssertClosed(TempArgument, Database::"Price List Header");
        AssertClosed(TempArgument, Database::"Price List Line");
        AssertClosed(TempArgument, Database::"Reservation Entry");
        AssertClosed(TempArgument, Database::"Tracking Specification");
        AssertClosed(TempArgument, Database::"Item Charge Assignment (Purch)");
        AssertClosed(TempArgument, Database::"Item Charge Assignment (Sales)");
    end;

    local procedure AssertClosed(var TempArgument: Record "Message Argument ori" temporary; TableNo: Integer)
    begin
        Assert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(TableNo, false), 'Table ' + Format(TableNo) + ' must stay write restricted.');
    end;

    // ---- #414: setup mode through the real Data.Records.Set ----

    [Test]
    procedure Setup414_AC1_ItemPricesAndCosts_Written()
    var
        Item: Record Item;
        LibraryInventory: Codeunit "Library - Inventory";
    begin
        // [SCENARIO #414 AC1] Inventory Cost Data Guard: the four price and cost fields are written in setup mode.
        LibraryInventory.CreateItem(Item);
        StartSetupMode(WindowState::Active);

        AssertWritten(SetRecord('Item', ItemKey(Item), Fields('UnitPrice', '111', 'UnitCost', '22')));
        AssertWritten(SetRecord('Item', ItemKey(Item), Fields('StandardCost', '33', 'LastDirectCost', '44')));

        Item.Get(Item."No.");
        Assert.AreEqual(111, Item."Unit Price", 'Unit Price');
        Assert.AreEqual(22, Item."Unit Cost", 'Unit Cost');
        Assert.AreEqual(33, Item."Standard Cost", 'Standard Cost');
        Assert.AreEqual(44, Item."Last Direct Cost", 'Last Direct Cost');
        StopSetupMode();
    end;

    [Test]
    [HandlerFunctions('SetupModeConfirm')]
    procedure Setup414_AC1_PriceList_WrittenAndActivatedWithItsChecks()
    var
        Customer: Record Customer;
        Item: Record Item;
        Header: Record "Price List Header";
        Line: Record "Price List Line";
        Vendor: Record Vendor;
        LibraryInventory: Codeunit "Library - Inventory";
        LibrarySales: Codeunit "Library - Sales";
        ListCode: Code[20];
    begin
        // [SCENARIO #414 AC1] Price List Restrict: header and line are written as Draft, then the header is activated.
        LibraryInventory.CreateItem(Item);
        LibrarySales.CreateCustomer(Customer);
        ListCode := NewListCode();
        StartSetupMode(WindowState::Active);
        ConfirmReply := true;

        AssertWritten(SetRecord('Price List Header', OneField('Code', ListCode), Fields('PriceType', 'Sale', 'SourceType', 'Customer')));
        AssertWritten(SetRecord('Price List Header', OneField('Code', ListCode), Fields('SourceNo_', Customer."No.", 'StartingDate', Format(WorkDate(), 0, 9))));
        Header.Get(ListCode);
        Assert.AreEqual(Customer.SystemId, Header."Source ID", 'The source checks run: Source ID is filled.');
        Assert.AreEqual(Customer."No.", Header."Assign-to No.", 'The source checks run: Assign-to No. is filled.');

        // [THEN] Without lines, a changed source type with the number of the old type runs the source check: Business Central
        // finds no such vendor and blanks the source, so the customer number is never stored for a vendor.
        if Vendor.Get(Customer."No.") then
            Vendor.Delete(false);
        AssertWritten(SetRecord('Price List Header', OneField('Code', ListCode), Fields('SourceType', 'Vendor', 'SourceNo_', Customer."No.")));
        Header.Get(ListCode);
        Assert.AreEqual(Header."Source Type"::Vendor, Header."Source Type", 'Source type changed.');
        Assert.AreEqual('', Header."Source No.", 'The customer number is not stored for a vendor.');
        Assert.IsTrue(IsNullGuid(Header."Source ID"), 'The customer ID is not stored for a vendor.');
        AssertWritten(SetRecord('Price List Header', OneField('Code', ListCode), Fields('SourceType', 'Customer', 'SourceNo_', Customer."No.")));
        Header.Get(ListCode);
        Assert.AreEqual(Customer.SystemId, Header."Source ID", 'The customer is set again.');

        AssertWritten(SetRecord('Price List Line', LineKey(ListCode, 10000), Fields('SourceType', 'Customer', 'SourceNo_', Customer."No.")));
        AssertWritten(SetRecord('Price List Line', LineKey(ListCode, 10000), Fields('AssetType', 'Item', 'AssetNo_', Item."No.")));
        AssertWritten(SetRecord('Price List Line', LineKey(ListCode, 10000), Fields('AmountType', 'Price', 'UnitPrice', '12')));

        // [THEN] A changed source type with the number of the old type runs the source check and is refused.
        AssertRefused(SetRecord('Price List Header', OneField('Code', ListCode), Fields('SourceType', 'Vendor', 'SourceNo_', Customer."No.")), '');
        Header.Get(ListCode);
        Assert.AreEqual(Header."Source Type"::Customer, Header."Source Type", 'Source type unchanged.');

        AssertWritten(SetRecord('Price List Header', OneField('Code', ListCode), OneField('Status', 'Active')));
        Header.Get(ListCode);
        Line.Get(ListCode, 10000);
        Assert.AreEqual(Header.Status::Active, Header.Status, 'Header active.');
        Assert.AreEqual(Line.Status::Active, Line.Status, 'Lines activated.');
        StopSetupMode();
    end;

    [Test]
    procedure Setup414_AC1_PriceListStatus_DeclinedOrInvalidIsRefused()
    var
        Item: Record Item;
        Header: Record "Price List Header";
        Line: Record "Price List Line";
        LibraryInventory: Codeunit "Library - Inventory";
        Response: JsonObject;
        ListCode: Code[20];
    begin
        // [SCENARIO #414] A status that Business Central declines, or whose checks fail, never answers Success.
        LibraryInventory.CreateItem(Item);
        ListCode := NewListCode();
        StartSetupMode(WindowState::Active);
        AssertWritten(SetRecord('Price List Header', OneField('Code', ListCode), Fields('PriceType', 'Sale', 'SourceType', 'All Customers')));
        AssertWritten(SetRecord('Price List Line', LineKey(ListCode, 10000), Fields('AssetType', 'Item', 'AssetNo_', Item."No.")));
        AssertWritten(SetRecord('Price List Line', LineKey(ListCode, 10000), Fields('AmountType', 'Price', 'UnitPrice', '12')));
        Commit();

        // [WHEN] The status question is declined. The event gives the answer, so it does not depend on the session having a UI.
        StatusQuestionDeclined := false;
        BindSubscription(this);
        Response := SetRecord('Price List Header', OneField('Code', ListCode), OneField('Status', 'Active'));
        UnbindSubscription(this);

        // [THEN] Business Central puts the old status back without an error, and this app refuses the write.
        Assert.IsTrue(StatusQuestionDeclined, 'The status question was reached and declined.');
        AssertRefused(Response, '');
        Assert.IsTrue(IsDeclinedStatusRefusal(Response), 'The refusal is the one this app raises.');
        Header.Get(ListCode);
        Line.Get(ListCode, 10000);
        Assert.AreEqual(Header.Status::Draft, Header.Status, 'Header stays Draft.');
        Assert.AreEqual(Line.Status::Draft, Line.Status, 'Line stays Draft.');

        // [GIVEN] A list for one customer without the customer number: the source check refuses the activation.
        ListCode := NewListCode();
        AssertWritten(SetRecord('Price List Header', OneField('Code', ListCode), Fields('PriceType', 'Sale', 'SourceType', 'Customer')));
        Commit();
        Response := SetRecord('Price List Header', OneField('Code', ListCode), OneField('Status', 'Active'));
        AssertRefused(Response, '');
        Assert.IsFalse(IsDeclinedStatusRefusal(Response), 'The refusal is the source check of Business Central.');
        Header.Get(ListCode);
        Assert.AreEqual(Header.Status::Draft, Header.Status, 'Invalid list stays Draft.');
        StopSetupMode();
    end;

    [Test]
    [HandlerFunctions('SetupModeConfirm')]
    procedure Setup414_AC1_PriceListActivate_DeclinedIsRefusedThenActivates()
    var
        Item: Record Item;
        Header: Record "Price List Header";
        Line: Record "Price List Line";
        LibraryInventory: Codeunit "Library - Inventory";
        PriceFeature: Codeunit "Price Feature Handler ori";
        Response: JsonObject;
        ListCode: Code[20];
        ResponseText: Text;
    begin
        // [SCENARIO #414] Price.List.Activate calls Validate with the new value, so xRec differs from Rec, as in
        // Data.Records.Set since core#2150. This proves the refusal on that path with every Foundation build.
        PriceFeature.SetEnabled(true);
        BindSubscription(PriceFeature);
        LibraryInventory.CreateItem(Item);
        ListCode := NewListCode();
        StartSetupMode(WindowState::Active);
        AssertWritten(SetRecord('Price List Header', OneField('Code', ListCode), Fields('PriceType', 'Sale', 'SourceType', 'All Customers')));
        AssertWritten(SetRecord('Price List Line', LineKey(ListCode, 10000), Fields('AssetType', 'Item', 'AssetNo_', Item."No.")));
        AssertWritten(SetRecord('Price List Line', LineKey(ListCode, 10000), Fields('AmountType', 'Price', 'UnitPrice', '12')));
        Commit();

        // [WHEN] The status question is declined.
        StatusQuestionDeclined := false;
        BindSubscription(this);
        Response := ActivateList(ListCode);
        UnbindSubscription(this);

        // [THEN] The refusal is the one this app raises and nothing changes.
        AssertRefused(Response, '');
        Response.WriteTo(ResponseText);
        Assert.IsTrue(StatusQuestionDeclined, 'The status question was reached and declined. ' + ResponseText);
        Assert.IsTrue(IsDeclinedStatusRefusal(Response), 'The refusal is the one this app raises. ' + ResponseText);
        Header.Get(ListCode);
        Line.Get(ListCode, 10000);
        Assert.AreEqual(Header.Status::Draft, Header.Status, 'Header stays Draft.');
        Assert.AreEqual(Line.Status::Draft, Line.Status, 'Line stays Draft.');

        // [THEN] The same list activates when the question is confirmed: a refusal leaves nothing behind.
        ConfirmReply := true;
        Response := ActivateList(ListCode);
        Response.WriteTo(ResponseText);
        Assert.AreEqual('Success', TextOf(Response, 'status'), ResponseText);
        Header.Get(ListCode);
        Line.Get(ListCode, 10000);
        Assert.AreEqual(Header.Status::Active, Header.Status, 'Header active.');
        Assert.AreEqual(Line.Status::Active, Line.Status, 'Line active.');
        StopSetupMode();
    end;

    [Test]
    procedure Setup414_AC1_ItemCategory_InsertUpdateAndParent()
    var
        ItemCategory: Record "Item Category";
        ParentCode: Code[20];
        ChildCode: Code[20];
    begin
        // [SCENARIO #414 AC1] Item Category Restrict: a category is inserted and its parent changed.
        ParentCode := NewListCode();
        ChildCode := NewListCode();
        StartSetupMode(WindowState::Active);
        AssertWritten(SetRecord('Item Category', OneField('Code', ParentCode), OneField('Description', 'Parent')));
        AssertWritten(SetRecord('Item Category', OneField('Code', ChildCode), OneField('Description', 'Child')));
        AssertWritten(SetRecord('Item Category', OneField('Code', ChildCode), OneField('ParentCategory', ParentCode)));
        ItemCategory.Get(ChildCode);
        Assert.AreEqual(ParentCode, ItemCategory."Parent Category", 'Parent');
        Assert.AreEqual(1, ItemCategory.Indentation, 'The parent trigger ran: the category is indented.');
        StopSetupMode();
    end;

    [Test]
    procedure Setup414_AC1_AttributeTables_Written()
    var
        Item: Record Item;
        Attribute: Record "Item Attribute";
        AttributeValue: Record "Item Attribute Value";
        NumericAttribute: Record "Item Attribute";
        Translation: Record "Item Attr. Value Translation";
        Mapping: Record "Item Attribute Value Mapping";
        LibraryInventory: Codeunit "Library - Inventory";
        Language: Code[10];
        NewName: Text;
    begin
        // [SCENARIO #414 AC1] Item Attr. Data Restrict and Item Category Restrict (mapping): all four attribute tables.
        LibraryInventory.CreateItem(Item);
        CreateAttribute(Attribute, Attribute.Type::Option);
        CreateAttribute(NumericAttribute, NumericAttribute.Type::Integer);
        Language := 'ISL';
        StartSetupMode(WindowState::Active);

        NewName := 'N' + NewListCode();
        AssertWritten(SetRecord('Item Attribute', NumberKey('ID', Attribute.ID), OneField('Name', NewName)));
        Attribute.Get(Attribute.ID);
        Assert.AreEqual(NewName, Attribute.Name, 'Attribute renamed.');

        AssertWritten(SetRecord('Item Attribute Value', ValueKey(Attribute.ID, 900001), OneField('Value', 'Red')));
        AssertWritten(SetRecord('Item Attribute Value', ValueKey(NumericAttribute.ID, 900002), OneField('Value', '17')));
        AttributeValue.Get(NumericAttribute.ID, 900002);
        Assert.AreEqual(17, AttributeValue."Numeric Value", 'The Value trigger fills Numeric Value.');

        AssertWritten(SetRecord('Item Attr. Value Translation', TranslationKey(Attribute.ID, 900001, Language), OneField('Name', 'Rautt')));
        Assert.IsTrue(Translation.Get(Attribute.ID, 900001, Language), 'Translation written.');

        AssertWritten(SetRecord('Item Attribute Value Mapping', MappingKey(Item."No.", Attribute.ID), NumberField('ItemAttributeValueID', 900001)));
        Assert.IsTrue(Mapping.Get(Database::Item, Item."No.", Attribute.ID), 'Mapping written.');
        StopSetupMode();
    end;

    [Test]
    procedure Setup414_AC1_VariantReferenceAndSku_Written()
    var
        Item: Record Item;
        Variant: Record "Item Variant";
        Reference: Record "Item Reference";
        SKU: Record "Stockkeeping Unit";
        Location: Record Location;
        Vendor: Record Vendor;
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryWarehouse: Codeunit "Library - Warehouse";
        LibraryPurchase: Codeunit "Library - Purchase";
    begin
        // [SCENARIO #414 AC1] Item Variant Restrict, Item Ref. Restrict and SKU Restrict.
        LibraryInventory.CreateItem(Item);
        LibraryWarehouse.CreateLocation(Location);
        LibraryPurchase.CreateVendor(Vendor);
        StartSetupMode(WindowState::Active);

        AssertWritten(SetRecord('Item Variant', VariantKey(Item."No.", 'V414'), OneField('Description', 'Variant')));
        Assert.IsTrue(Variant.Get(Item."No.", 'V414'), 'Variant written.');

        AssertWritten(SetRecord('Item Reference', ReferenceKey(Item."No.", 'REF414'), OneField('Description', 'Reference')));
        Reference.SetRange("Item No.", Item."No.");
        Assert.IsFalse(Reference.IsEmpty(), 'Reference written.');

        AssertWritten(SetRecord('Stockkeeping Unit', SkuKey(Location.Code, Item."No."), OneField('UnitCost', '5')));
        AssertWritten(SetRecord('Stockkeeping Unit', SkuKey(Location.Code, Item."No."), OneField('VendorNo_', Vendor."No.")));
        SKU.Get(Location.Code, Item."No.", '');
        Assert.AreEqual(Vendor."No.", SKU."Vendor No.", 'Vendor written.');
        StopSetupMode();
    end;

    [Test]
    procedure Setup414_AC2_OutsideSetupMode_RefusedAsBefore()
    var
        Item: Record Item;
        LibraryInventory: Codeunit "Library - Inventory";
        State: Option Active,Expired,ApprovedBeforeWindow,Off;
    begin
        // [SCENARIO #414 AC2] No window, an expired window and a source approved only before it: refused as before.
        LibraryInventory.CreateItem(Item);
        foreach State in "Window States"() do begin
            StartSetupMode(State);
            AssertRefused(SetRecord('Item', ItemKey(Item), OneField('UnitPrice', '9')), 'Inventory.Price.Update');
            AssertRefused(SetRecord('Item', ItemKey(Item), OneField('UnitCost', '9')), 'Inventory.Cost.Update');
            AssertRefused(SetRecord('Price List Header', OneField('Code', NewListCode()), OneField('Description', 'x')), 'Price.List.Set');
            AssertRefused(SetRecord('Price List Line', LineKey(NewListCode(), 10000), OneField('UnitPrice', '1')), 'Price.List.Set');
            AssertRefused(SetRecord('Item Category', OneField('Code', NewListCode()), OneField('Description', 'x')), 'Inventory.ItemCategory.Set');
            AssertRefused(SetRecord('Item Attribute Value Mapping', MappingKey(Item."No.", 1), NumberField('ItemAttributeValueID', 1)), 'Inventory.ItemCategory.Set');
            AssertRefused(SetRecord('Item Attribute', NumberKey('ID', 900003), OneField('Name', 'x')), '');
            AssertRefused(SetRecord('Item Attribute Value', ValueKey(900003, 1), OneField('Value', 'x')), '');
            AssertRefused(SetRecord('Item Attr. Value Translation', TranslationKey(900003, 1, 'ISL'), OneField('Name', 'x')), '');
            AssertRefused(SetRecord('Item Variant', VariantKey(Item."No.", 'V414'), OneField('Description', 'x')), 'Inventory.ItemVariant.Create');
            AssertRefused(SetRecord('Item Reference', ReferenceKey(Item."No.", 'REF414'), OneField('Description', 'x')), 'Inventory.ItemReference.Set');
            AssertRefused(SetRecord('Stockkeeping Unit', SkuKey('', Item."No."), OneField('UnitCost', '1')), 'Inventory.SKU.Create');
            AssertRefused(SetRecord('Inventory Setup ori', OneField('PrimaryKey', ''), OneField('TransfersEnabled', 'true')), '');
            StopSetupMode();
        end;
        Item.Get(Item."No.");
        Assert.AreEqual(0, Item."Unit Price", 'Nothing written.');
    end;

    [Test]
    procedure Setup414_AC3_PairedRows_StayClosedInSetupMode()
    begin
        // [SCENARIO #414 AC3] Reservation WriteGuard, Tracking Data Restrict and Item Charge Restrict keep their tables closed.
        StartSetupMode(WindowState::Active);
        AssertRefused(SetRecord('Reservation Entry', NumberKey('EntryNo_', 900004), OneField('Description', 'x')), '');
        AssertRefused(SetRecord('Tracking Specification', NumberKey('EntryNo_', 900004), OneField('Description', 'x')), '');
        AssertRefused(SetRecord('Item Charge Assignment (Purch)', ChargeKey(), OneField('Description', 'x')), '');
        AssertRefused(SetRecord('Item Charge Assignment (Sales)', ChargeKey(), OneField('Description', 'x')), '');
        StopSetupMode();
    end;

    [Test]
    procedure Setup414_FieldAccessRows_StillClose()
    var
        Item: Record Item;
        LibraryInventory: Codeunit "Library - Inventory";
    begin
        // [SCENARIO #414] An explicit Field Access row (Write or Both) still closes the field or table in setup mode.
        LibraryInventory.CreateItem(Item);
        AddFieldAccess(Database::Item, Item.FieldNo("Unit Price"), 2);
        AddFieldAccess(Database::"Item Category", 0, 0);
        StartSetupMode(WindowState::Active);
        AssertRefused(SetRecord('Item', ItemKey(Item), OneField('UnitPrice', '9')), '');
        AssertRefused(SetRecord('Item Category', OneField('Code', NewListCode()), OneField('Description', 'x')), '');
        StopSetupMode();
        RemoveFieldAccess(Database::Item);
        RemoveFieldAccess(Database::"Item Category");
    end;

    [Test]
    procedure Setup414_RestrictedPermissions_ItemPriceWritten()
    var
        Item: Record Item;
        LibraryInventory: Codeunit "Library - Inventory";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        // [SCENARIO #414] A user without SUPER writes in setup mode with the ordinary permission sets.
        LibraryInventory.CreateItem(Item);
        StartSetupMode(WindowState::Active);
        LowerPermissions.SetExactPermissionSet('D365 BUS FULL ACCESS');
        LowerPermissions.AddPermissionSet('BIFROST Full ori');
        AssertWritten(SetRecord('Item', ItemKey(Item), OneField('UnitPrice', '7')));
        LowerPermissions.SetOutsideO365Scope();
        StopSetupMode();
    end;

    [Test]
    procedure Setup414_AC4_ScopeTextNamesWhatOpensAndStaysClosed()
    var
        SetupModeFacade: Codeunit "Bifrost Setup Mode ori";
        ScopeText: TextBuilder;
        Text: Text;
    begin
        // [SCENARIO #414 AC4] The app adds its lines to the setup mode text.
        SetupModeFacade.OnCollectSetupModeScope(ScopeText);
        Text := ScopeText.ToText();
        Assert.IsTrue(Text.Contains('Inventory.AttributeDefinition.Create'), 'The limit for new attributes is named.');
    end;

    [ConfirmHandler]
    procedure SetupModeConfirm(Question: Text[1024]; var Reply: Boolean)
    begin
        Reply := ConfirmReply;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Price List Header", OnUpdateStatusOnBeforeConfirmStatus, '', false, false)]
    local procedure DeclineStatusQuestion(var Confirmed: Boolean; var IsHandled: Boolean)
    begin
        Confirmed := false;
        IsHandled := true;
        StatusQuestionDeclined := true;
    end;

    local procedure IsDeclinedStatusRefusal(Response: JsonObject): Boolean
    var
        ErrorText: Text;
    begin
        // English and Icelandic text of StatusNotChangedErr in Price List Restrict ori.
        ErrorText := TextOf(Response, 'error');
        exit(ErrorText.Contains('keeps the status') or ErrorText.Contains('heldur stöðunni'));
    end;

    local procedure "Window States"() States: List of [Integer]
    begin
        States.Add(WindowState::Off);
        States.Add(WindowState::Expired);
        States.Add(WindowState::ApprovedBeforeWindow);
    end;

    // Foundation keeps the setup window and the source approval internal; the test sets both rows by RecordRef.
    local procedure StartSetupMode(State: Option Active,Expired,ApprovedBeforeWindow,Off)
    var
        Setup: RecordRef;
        Source: RecordRef;
        Until_: DateTime;
    begin
        StopSetupMode();
        Setup.Open(10077901);
        if not Setup.FindFirst() then begin
            Setup.Init();
            Setup.Insert(false);
        end;
        Until_ := CurrentDateTime() + 600000;
        if State = State::Expired then
            Until_ := CurrentDateTime() - 60000;
        if not WriteGuardSaved then begin
            WriteGuardBefore := Setup.Field(17).Value;
            WriteGuardSaved := true;
        end;
        // The change log write guard refuses before this app's guards do; open it so their refusal is what is seen.
        Setup.Field(17).Value := 0;
        Setup.Field(39).Value := State <> State::Off;
        Setup.Field(40).Value := CurrentDateTime() - 120000;
        Setup.Field(41).Value := Until_;
        Setup.Field(42).Value := UserSecurityId();
        Setup.Modify(false);

        Source.Open(10078327);
        Source.Init();
        Source.Field(1).Value := UserSecurityId();
        Source.Field(2).Value := SessionSourceTok;
        Source.Field(3).Value := CurrentDateTime() - 30000;
        Source.Field(8).Value := State <> State::ApprovedBeforeWindow;
        if State <> State::ApprovedBeforeWindow then
            Source.Field(9).Value := Until_;
        Source.Insert(false);
    end;

    local procedure StopSetupMode()
    var
        Setup: RecordRef;
        Source: RecordRef;
    begin
        Setup.Open(10077901);
        if Setup.FindFirst() then begin
            Setup.Field(39).Value := false;
            Setup.Field(40).Value := 0DT;
            Setup.Field(41).Value := 0DT;
            if WriteGuardSaved then
                Setup.Field(17).Value := WriteGuardBefore;
            Setup.Modify(false);
        end;
        Source.Open(10078327);
        Source.Field(1).SetRange(UserSecurityId());
        Source.Field(2).SetRange(SessionSourceTok);
        Source.DeleteAll(false);
    end;

    local procedure SetRecord(TableName: Text; PrimaryKey: JsonObject; FieldValues: JsonObject): JsonObject
    var
        Request: JsonObject;
        Entry: JsonObject;
        Data: JsonArray;
    begin
        Entry.Add('primaryKey', PrimaryKey);
        Entry.Add('fields', FieldValues);
        Data.Add(Entry);
        Request.Add('tableName', TableName);
        Request.Add('data', Data);
        exit(Send("Message Type ori"::"Data.Records.Set", Request));
    end;

    local procedure ActivateList(ListCode: Code[20]): JsonObject
    begin
        exit(Send("Message Type ori"::"Price.List.Activate", OneField('code', ListCode)));
    end;

    local procedure Send(MessageType: Enum "Message Type ori"; Request: JsonObject) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseContentType: Text[100];
        RequestText: Text;
        ResponseText: Text;
    begin
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.Execute(MessageType, "Message Version ori"::"1.0", '', SessionSourceTok, 'application/json', RequestContent, ResponseContent, ResponseContentType, false);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    local procedure AssertWritten(Response: JsonObject)
    var
        ResponseText: Text;
    begin
        Response.WriteTo(ResponseText);
        Assert.AreEqual('Success', TextOf(Response, 'status'), ResponseText);
        // A lifted guard leaves no "use this message type" hint in a successful answer.
        Assert.IsFalse(ResponseText.Contains('Price.List.Set') or ResponseText.Contains('Inventory.Price.Update') or
            ResponseText.Contains('Inventory.ItemCategory') or ResponseText.Contains('Inventory.SKU'), ResponseText);
    end;

    local procedure AssertRefused(Response: JsonObject; ExpectedHint: Text)
    var
        ResponseText: Text;
    begin
        Response.WriteTo(ResponseText);
        Assert.AreEqual('Error', TextOf(Response, 'status'), ResponseText);
        if ExpectedHint <> '' then begin
            Assert.AreEqual('PermissionDenied', TextOf(Response, 'code'), ResponseText);
            Assert.IsTrue(ResponseText.Contains(ExpectedHint), ResponseText);
        end;
    end;

    local procedure TextOf(Response: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        if Response.Get(Name, Token) then
            exit(Token.AsValue().AsText());
    end;

    local procedure NewListCode(): Code[20]
    begin
        exit(CopyStr('T414' + DelChr(Format(CreateGuid()), '=', '{}-'), 1, 10));
    end;

    local procedure CreateAttribute(var Attribute: Record "Item Attribute"; AttributeType: Option)
    begin
        Attribute.Init();
        Attribute.ID := 0;
        Attribute.Name := NewListCode();
        Attribute.Type := AttributeType;
        Attribute.Insert(true);
    end;

    local procedure AddFieldAccess(TableNo: Integer; FieldNo: Integer; RestrictionType: Integer)
    var
        FieldAccess: RecordRef;
    begin
        // Field Access ori is internal in Foundation: user, table, field and restriction type.
        FieldAccess.Open(10077889);
        FieldAccess.Init();
        FieldAccess.Field(1).Value := UserSecurityId();
        FieldAccess.Field(2).Value := TableNo;
        FieldAccess.Field(3).Value := FieldNo;
        FieldAccess.Field(10).Value := RestrictionType;
        FieldAccess.Insert(false);
    end;

    local procedure RemoveFieldAccess(TableNo: Integer)
    var
        FieldAccess: RecordRef;
    begin
        FieldAccess.Open(10077889);
        FieldAccess.Field(1).SetRange(UserSecurityId());
        FieldAccess.Field(2).SetRange(TableNo);
        FieldAccess.DeleteAll(false);
    end;

    local procedure OneField(Name: Text; Value: Text) Result: JsonObject
    begin
        Result.Add(Name, Value);
    end;

    local procedure Fields(Name1: Text; Value1: Text; Name2: Text; Value2: Text) Result: JsonObject
    begin
        Result.Add(Name1, Value1);
        Result.Add(Name2, Value2);
    end;

    local procedure NumberKey(Name: Text; Value: Integer) Result: JsonObject
    begin
        Result.Add(Name, Value);
    end;

    local procedure NumberField(Name: Text; Value: Integer): JsonObject
    begin
        exit(NumberKey(Name, Value));
    end;

    local procedure ItemKey(Item: Record Item): JsonObject
    begin
        exit(OneField('No_', Item."No."));
    end;

    local procedure LineKey(ListCode: Code[20]; LineNo: Integer) Result: JsonObject
    begin
        Result.Add('PriceListCode', ListCode);
        Result.Add('LineNo_', LineNo);
    end;

    local procedure ValueKey(AttributeId: Integer; ValueId: Integer) Result: JsonObject
    begin
        Result.Add('AttributeID', AttributeId);
        Result.Add('ID', ValueId);
    end;

    local procedure TranslationKey(AttributeId: Integer; ValueId: Integer; Language: Code[10]) Result: JsonObject
    begin
        Result := ValueKey(AttributeId, ValueId);
        Result.Add('LanguageCode', Language);
    end;

    local procedure MappingKey(ItemNo: Code[20]; AttributeId: Integer) Result: JsonObject
    begin
        Result.Add('TableID', Database::Item);
        Result.Add('No_', ItemNo);
        Result.Add('ItemAttributeID', AttributeId);
    end;

    local procedure VariantKey(ItemNo: Code[20]; VariantCode: Code[10]) Result: JsonObject
    begin
        Result.Add('ItemNo_', ItemNo);
        Result.Add('Code', VariantCode);
    end;

    local procedure ReferenceKey(ItemNo: Code[20]; ReferenceNo: Code[50]) Result: JsonObject
    begin
        Result.Add('ItemNo_', ItemNo);
        Result.Add('VariantCode', '');
        Result.Add('UnitofMeasure', '');
        Result.Add('ReferenceType', ' ');
        Result.Add('ReferenceTypeNo_', '');
        Result.Add('ReferenceNo_', ReferenceNo);
    end;

    local procedure SkuKey(LocationCode: Code[10]; ItemNo: Code[20]) Result: JsonObject
    begin
        Result.Add('LocationCode', LocationCode);
        Result.Add('ItemNo_', ItemNo);
        Result.Add('VariantCode', '');
    end;

    local procedure ChargeKey() Result: JsonObject
    begin
        Result.Add('DocumentType', 'Order');
        Result.Add('DocumentNo_', 'T414NONE');
        Result.Add('DocumentLineNo_', 10000);
        Result.Add('LineNo_', 10000);
    end;
}
