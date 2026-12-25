namespace Origo.Bifrost.Inventory;

using Origo.Bifrost;

/// <summary>
/// Registers Bifrost Inventory with Foundation's application registry.
/// Registers the Inventory Setup page as the app setup page.
/// </summary>
codeunit 10076845 "Inventory Registration ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"App Registry ori", OnRegisterApps, '', false, false)]
    local procedure RegisterApp(var Apps: Record "Registered App ori" temporary)
    var
        AppRegistry: Codeunit "App Registry ori";
        AppInfo: ModuleInfo;
    begin
        NavApp.GetCurrentModuleInfo(AppInfo);
        // no HttpClient in app/src; the HttpClient matches are only the NAV App Setting field "Allow HttpClient Requests" read in Setup/InventoryWizardMgt.Codeunit.al and Setup/InventorySetupWizard.Page.al; Foundation licensing calls do not count
        AppRegistry.AddApp(Apps, AppInfo.Id(), CopyStr(AppInfo.Name(), 1, 250), Page::"Inventory Setup ori", false);
    end;
}
