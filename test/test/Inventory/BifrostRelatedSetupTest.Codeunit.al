namespace Origo.Bifrost.Inventory.Test;

using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;

/// <summary>
/// Checks that the Bifröst page links Inventory Setup, and which permission sets can see and use that action.
/// A TestPage cannot read the promoted reference BifrostInventorySetup_Promoted, so the tests read the action
/// BifrostInventorySetup that it points to.
/// </summary>
codeunit 97910 "Bifrost Related Setup Test ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";

    [Test]
    [HandlerFunctions('InventorySetupHandler')]
    procedure BifrostPage_InventorySetupAction_OpensSetupPage()
    var
        Bifrost: TestPage "Bifrost ori";
    begin
        Bifrost.OpenView();
        Assert.IsTrue(Bifrost.BifrostInventorySetup.Visible(), 'Inventory Setup action must be visible on the Bifröst page.');
        Assert.IsTrue(Bifrost.BifrostInventorySetup.Enabled(), 'Inventory Setup action must be enabled.');
        Bifrost.BifrostInventorySetup.Invoke();
        Bifrost.Close();
    end;

    [Test]
    [HandlerFunctions('InventorySetupHandler')]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure InventorySetupAction_FullPermissions_OpensSetupPage()
    begin
        CheckActionOpensSetupPage('BIFROST Full ori');
    end;

    [Test]
    [HandlerFunctions('InventorySetupHandler')]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure InventorySetupAction_ReadPermissions_OpensSetupPage()
    begin
        CheckActionOpensSetupPage('BIFROST Read ori');
    end;

    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure InventorySetupAction_NoSetupPermission_NotAvailable()
    var
        InventorySetup: Record "Inventory Setup ori";
        Bifrost: TestPage "Bifrost ori";
        SetupPage: TestPage "Inventory Setup ori";
        ActionVisible: Boolean;
        ActionEnabled: Boolean;
    begin
        // [GIVEN] A user who can open the Bifröst page and has no permission to Inventory Setup.
        LowerTo('BIFROST LicAdm ori');

        // [THEN] Control: the permission set is refused access to Inventory Setup.
        Assert.IsFalse(InventorySetup.ReadPermission(), 'The permission set must not read Inventory Setup.');
        asserterror SetupPage.OpenView();
        Assert.AreEqual('DB:ClientReadDenied', GetLastErrorCode(), 'Opening Inventory Setup must fail with a permission error.');

        // [WHEN] The user opens the Bifröst page.
        Bifrost.OpenView();

        // [THEN] Bifrost Setup is there, so the page is open, but Inventory Setup is not available.
        Assert.IsTrue(Bifrost.BifrostSetup.Visible(), 'Bifrost Setup must be visible on the Bifröst page.');
        Assert.IsFalse(TryReadSetupAction(Bifrost, ActionVisible, ActionEnabled), 'Inventory Setup must not be on the Bifröst page. Visible: ' + Format(ActionVisible) + ', enabled: ' + Format(ActionEnabled));
        Bifrost.Close();
    end;

    [PageHandler]
    procedure InventorySetupHandler(var SetupPage: TestPage "Inventory Setup ori")
    begin
        Assert.IsTrue(SetupPage.Attributes.Visible(), 'The Inventory Setup page must open from the Bifröst page.');
    end;

    local procedure CheckActionOpensSetupPage(PermissionSetId: Code[20])
    var
        Bifrost: TestPage "Bifrost ori";
        ActionVisible: Boolean;
        ActionEnabled: Boolean;
    begin
        LowerTo(PermissionSetId);
        Bifrost.OpenView();
        Assert.IsTrue(TryReadSetupAction(Bifrost, ActionVisible, ActionEnabled), 'Inventory Setup action must be on the Bifröst page.');
        Assert.IsTrue(ActionVisible, 'Inventory Setup action must be visible on the Bifröst page.');
        Assert.IsTrue(ActionEnabled, 'Inventory Setup action must be enabled.');
        Bifrost.BifrostInventorySetup.Invoke();
        Bifrost.Close();
    end;

    local procedure LowerTo(PermissionSetId: Code[20])
    var
        InventorySetup: Record "Inventory Setup ori";
        LibraryLowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        // The setup page adds its record on open. A user with read permission only needs it to exist.
        LibraryLowerPermissions.SetOutsideO365Scope();
        InventorySetup.InsertIfNotExists();
        LibraryLowerPermissions.SetExactPermissionSet(PermissionSetId);
        // The standard baseline of a Business Central user. The Bifröst page reads My Notifications when it opens.
        LibraryLowerPermissions.AddPermissionSet('D365 BASIC');
    end;

    [TryFunction]
    local procedure TryReadSetupAction(var Bifrost: TestPage "Bifrost ori"; var ActionVisible: Boolean; var ActionEnabled: Boolean)
    begin
        ActionVisible := Bifrost.BifrostInventorySetup.Visible();
        ActionEnabled := Bifrost.BifrostInventorySetup.Enabled();
    end;
}
