namespace Origo.Bifrost.Inventory;

using Origo.Bifrost;

/// <summary>Reports this app's company domain setup to Help.Apps.Get without changing company data.</summary>
codeunit 10076957 "Inventory App Status ori"
{
    Access = Internal;
    InherentEntitlements = X;
    InherentPermissions = X;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Help Apps Events ori", 'OnGetAppStatus', '', false, false)]
    local procedure GetAppStatus(AppId: Guid; Detail: Boolean; var AppStatus: Codeunit "Help App Status ori")
    var
        Setup: Record "Inventory Setup ori";
        ThisModule: ModuleInfo;
        Ready: Boolean;
        ChooseDomainsTxt: Label 'Choose the inventory domains to use', Comment = 'is-IS=Veldu birgðasviðin sem á að nota';
        OpenSetupTxt: Label 'Open Inventory Setup and enable the domains your company needs. Suggest Setup can help you choose.', Comment = 'is-IS=Opnaðu Uppsetningu birgða og virkjaðu sviðin sem fyrirtækið þarf. Tillaga að uppsetningu getur hjálpað þér að velja.';
        ReadTypesTxt: Label 'Read the available inventory message types with Help.MessageTypes.Get.', Comment = 'is-IS=Lestu tiltækar birgðaskilaboðategundir með Help.MessageTypes.Get.';
        OptionalDomainsTxt: Label 'Enable only the domains you need. Other domains can stay off; posting also needs the BIFROST InvPost ori permission set.', Comment = 'is-IS=Virkjaðu aðeins sviðin sem þú þarft. Önnur svið mega vera óvirk; bókun þarf einnig heimildasafnið BIFROST InvPost ori.';
        SetupUnreadableTxt: Label 'Inventory Setup cannot be read. An administrator can assign the BIFROST Read ori permission set.', Comment = 'is-IS=Ekki er hægt að lesa Uppsetningu birgða. Kerfisstjóri getur úthlutað heimildasafninu BIFROST Read ori.';
    begin
        NavApp.GetCurrentModuleInfo(ThisModule);
        if AppId <> ThisModule.Id then
            exit;

        // Foundation asks every app, so a caller without read on this setup gets an answer, not an error.
        if not Setup.ReadPermission() then begin
            AppStatus.SetReady(false);
            AppStatus.SetNextStep(SetupUnreadableTxt, '', 0);
            if Detail then
                AppStatus.AddNote(OptionalDomainsTxt);
            exit;
        end;

        Setup.SetLoadFields(
            Setup.Attributes,
            Setup."Transfer Orders",
            Setup.Assembly,
            Setup.Reservations,
            Setup."Item Tracking",
            Setup."Phys. Inventory",
            Setup.Costing,
            Setup.Reclassification,
            Setup."Item Application",
            Setup."Inventory Period",
            Setup."Item Price",
            Setup."Item Reference",
            Setup.Availability,
            Setup."Item Charge",
            Setup."Item Category",
            Setup."Item Substitution",
            Setup."Purchase Returns",
            Setup."Catalog Items",
            Setup.Planning);
        if Setup.Get() then
            Ready := Setup.Attributes or
                Setup."Transfer Orders" or
                Setup.Assembly or
                Setup.Reservations or
                Setup."Item Tracking" or
                Setup."Phys. Inventory" or
                Setup.Costing or
                Setup.Reclassification or
                Setup."Item Application" or
                Setup."Inventory Period" or
                Setup."Item Price" or
                Setup."Item Reference" or
                Setup.Availability or
                Setup."Item Charge" or
                Setup."Item Category" or
                Setup."Item Substitution" or
                Setup."Purchase Returns" or
                Setup."Catalog Items" or
                Setup.Planning;
        AppStatus.SetReady(Ready);
        if Ready then
            AppStatus.SetNextStep(ReadTypesTxt, 'Help.MessageTypes.Get', 0)
        else
            AppStatus.SetNextStep(OpenSetupTxt, '', Page::"Inventory Setup ori");
        if not Detail then
            exit;
        AppStatus.AddStep('DOMAINS', ChooseDomainsTxt, Ready);
        AppStatus.SetStepAction('DOMAINS', '', Page::"Inventory Setup ori", OpenSetupTxt);
        AppStatus.AddNote(OptionalDomainsTxt);
    end;
}
