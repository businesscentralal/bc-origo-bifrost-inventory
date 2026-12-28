namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Item;
using Microsoft.Pricing.PriceList;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.Environment.Configuration;
using System.TestLibraries.Utilities;

/// <summary>Issue 392: the feature check for a caller with few rights, with and without Microsoft's standard right to the feature status.</summary>
codeunit 97924 "Price Feature Perm Tests ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Inventory Test Library ori";
        PriceFeature: Codeunit "Price Feature Handler ori";
        PriceFeatureBound: Boolean;

    /// <summary>Feature off: the restricted caller gets the feature refusal, not a permission or native error.</summary>
    [Test]
    procedure Issue392_RestrictedCaller_FeatureOff_Refused()
    var
        Header: Record "Price List Header";
        Response: JsonObject;
        ListCode: Code[20];
    begin
        Prepare(false, true);
        ListCode := NewCode();
        Response := CallSet(ListCode, 'ANY', true);
        Assert.AreEqual('PreconditionFailed', ReadText(Response, 'code'), Format(Response));
        Assert.IsTrue(ReadText(Response, 'error').Contains('New sales pricing experience'), Format(Response));
        Assert.IsFalse(Header.Get(ListCode), 'Nothing is written.');
    end;

    /// <summary>Feature on: the same caller writes the Draft list.</summary>
    [Test]
    procedure Issue392_RestrictedCaller_FeatureOn_Succeeds()
    var
        Header: Record "Price List Header";
        Response: JsonObject;
        ItemNo: Code[20];
        ListCode: Code[20];
    begin
        ItemNo := Prepare(true, true);
        ListCode := NewCode();
        Response := CallSet(ListCode, ItemNo, true);
        Assert.AreEqual('Success', ReadText(Response, 'status'), Format(Response));
        Assert.IsTrue(Header.Get(ListCode), 'The Draft list is written.');
    end;

    /// <summary>A failed read of the feature status is a Business Central error, not a feature that is off.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Issue392_CallerWithoutStatusRight_ReadErrorIsReported()
    var
        Item: Record Item;
        Header: Record "Price List Header";
        Setup: Record "Inventory Setup ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Response: JsonObject;
        ItemNo: Code[20];
        ListCode: Code[20];
        OriginalDomain: Boolean;
        Written: Boolean;
    begin
        // Explicit commits; the fixture is removed before assertions.
        LowerPermissions.SetOutsideO365Scope();
        Setup.InsertIfNotExists();
        OriginalDomain := Setup."Item Price";
        ItemNo := Prepare(true, false);
        Commit();
        ListCode := NewCode();
        Response := CallSet(ListCode, ItemNo, false);
        LowerPermissions.SetOutsideO365Scope();
        Written := Header.Get(ListCode);
        if Item.Get(ItemNo) then
            Item.Delete(true);
        Setup.Get('');
        Setup."Item Price" := OriginalDomain;
        Setup.Modify(true);
        Commit();
        Assert.AreEqual('BusinessCentralError', ReadText(Response, 'code'), Format(Response));
        Assert.IsFalse(ReadText(Response, 'error').Contains('New sales pricing experience'), Format(Response));
        Assert.IsFalse(Written, 'Nothing is written.');
    end;

    local procedure Prepare(FeatureEnabled: Boolean; MayReadStatus: Boolean): Code[20]
    var
        FeatureStatus: Record "Feature Data Update Status";
        Header: Record "Price List Header";
        Item: Record Item;
        Inventory: Codeunit "Library - Inventory";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        LowerPermissions.SetOutsideO365Scope();
        Library.Initialize();
        Library.EnableItemPrice();
        Inventory.CreateItem(Item);
        if not PriceFeatureBound then
            PriceFeatureBound := BindSubscription(PriceFeature);
        PriceFeature.SetEnabled(FeatureEnabled);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Price List User');
        Assert.IsTrue(Header.WritePermission(), 'The caller maintains price lists.');
        if MayReadStatus then
            LowerPermissions.AddPermissionSet('Inv Feature Status');
        Assert.AreEqual(MayReadStatus, FeatureStatus.ReadPermission(), 'The right to read the feature status.');
        exit(Item."No.");
    end;

    local procedure CallSet(ListCode: Code[20]; ItemNo: Code[20]; OmitCommit: Boolean): JsonObject
    var
        Lines: JsonArray;
        Line: JsonObject;
        Request: JsonObject;
    begin
        Line.Add('lineNo', 10000);
        Line.Add('productNo', ItemNo);
        Line.Add('unitPrice', 77.25);
        Lines.Add(Line);
        Request.Add('code', ListCode);
        Request.Add('priceType', 'Sales');
        Request.Add('lines', Lines);
        exit(Library.ExecuteType("Message Type ori"::"Price.List.Set", '', Request, OmitCommit));
    end;

    local procedure NewCode(): Code[20]
    begin
        exit(CopyStr('PL' + DelChr(Format(CreateGuid(), 0, 4), '=', '-'), 1, 20));
    end;

    local procedure ReadText(Response: JsonObject; FieldName: Text): Text
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Response.Get(FieldName, Token), 'Response must include ' + FieldName);
        exit(Token.AsValue().AsText());
    end;
}
