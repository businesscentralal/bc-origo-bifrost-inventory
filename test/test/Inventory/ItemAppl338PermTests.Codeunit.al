namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Item;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;

/// <summary>#338 permissions: table Item is needed only to tell an unknown item from an item without entries.</summary>
codeunit 97921 "Item Appl. 338 Perm Tests ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        Helper: Codeunit "Assembly Order Test Helper";
        LowerPermissions: Codeunit "Library - Lower Permissions";

    [Test]
    procedure UnknownItemWithoutItemRead_IsPermissionDeniedIn1033()
    begin
        VerifyDenied(1033);
    end;

    [Test]
    procedure UnknownItemWithoutItemRead_IsPermissionDeniedIn1039()
    begin
        VerifyDenied(1039);
    end;

    local procedure VerifyDenied(LanguageId: Integer)
    var
        Setup: Record "Inventory Setup ori";
        Item: Record Item;
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        ItemCaption: Text;
        PreviousLanguage: Integer;
    begin
        // Story #338 (ruling Q6) | Time: none | Risk: effective native permissions.
        LowerPermissions.AddPermissionSet('BIFROST InvPost ori');
        Setup.InsertIfNotExists();
        Setup.Get();
        Setup."Item Application" := true;
        Setup.Modify();
        Request.Add('itemNo', 'ZZ338-NO-ITEM');
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        ItemCaption := Item.TableCaption();
        Commit();
        LowerPermissions.SetOutsideO365Scope();
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        LowerPermissions.AddPermissionSet('Inv Appl No Item');
        Assert.IsFalse(Setup.WritePermission(), 'Fixture setup permissions must not reach the caller.');
        Assert.IsFalse(Item.ReadPermission(), 'The caller must not read table Item.');
        Helper.ProcessMessage("Message Type ori"::"Inventory.ItemApplication.Get", Request, Response);
        LowerPermissions.SetOutsideO365Scope();
        GlobalLanguage(PreviousLanguage);
        Response.Get('code', Token);
        Assert.AreEqual('PermissionDenied', Token.AsValue().AsText(), Format(Response));
        Response.Get('error', Token);
        Assert.IsTrue(StrPos(Token.AsValue().AsText(), ItemCaption) > 0, Format(Response));
    end;
}
