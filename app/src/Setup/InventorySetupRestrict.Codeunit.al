namespace Origo.Bifrost.Inventory;

using Origo.Bifrost;

/// <summary>
/// Refuses Data.Records.Set against Inventory Setup. Reads via Data.Records.Get stay allowed.
/// While Foundation setup mode is active for the running message, this app lifts its Data.Records.Set guards on
/// its master data (#414, Gunnar 27.12.2026): item prices and costs, price lists, categories, attributes,
/// variants, item references, stockkeeping units and Inventory Setup. Reservation entries, tracking
/// specifications and item charge assignments stay closed, because Business Central builds them as paired rows.
/// Foundation logs each successful Data.Records.Set write made in setup mode, so the guards do not log.
/// </summary>
codeunit 10076923 "Inventory Setup Restrict ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    var
        SetupModeScopeTxt: Label 'Bifrost Inventory: Data.Records.Set also writes item prices and costs (Unit Price, Unit Cost, Standard Cost, Last Direct Cost), price list headers and lines, item categories, item attributes with their values, translations and mappings, item variants, item references, stockkeeping units and Inventory Setup. Reservation entries, tracking specifications and item charge assignments stay closed. Data.Records.Set cannot create a new item attribute; use Inventory.AttributeDefinition.Create.', Comment = 'is-IS=Bifröst birgðir: Data.Records.Set skrifar einnig vöruverð og kostnaðarverð (einingarverð, kostnaðarverð einingar, staðlað kostnaðarverð, síðasta innkaupsverð), verðlistahausa og verðlistalínur, vöruflokka, eigindir vöru ásamt gildum, þýðingum og vörpunum, afbrigði vöru, vörutilvísanir, birgðageymsluvörur og Uppsetningu birgða. Frátekningarfærslur, rakningarlýsingar og úthlutanir kostnaðarauka eru áfram lokaðar. Data.Records.Set getur ekki stofnað nýja eigind vöru; notaðu Inventory.AttributeDefinition.Create.';

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", 'OnAfterIsTableWriteRestrictedForDataRecords', '', false, false)]
    local procedure RestrictSetupTable(TableNo: Integer; var IsRestricted: Boolean)
    var
        SetupMode: Codeunit "Bifrost Setup Mode ori";
    begin
        if IsTableRestricted(TableNo, SetupMode.IsActive()) then
            IsRestricted := true;
    end;

    /// <summary>
    /// Decides whether this codeunit restricts the table. Inventory Setup is open only while setup mode is active.
    /// </summary>
    /// <param name="TableNo">The table being checked.</param>
    /// <param name="SetupModeActive">True while Foundation setup mode is active for the running message.</param>
    /// <returns>True when this app restricts the table.</returns>
    internal procedure IsTableRestricted(TableNo: Integer; SetupModeActive: Boolean): Boolean
    begin
        exit((TableNo = Database::"Inventory Setup ori") and not SetupModeActive);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Bifrost Setup Mode ori", OnCollectSetupModeScope, '', false, false)]
    local procedure CollectSetupModeScope(var ScopeText: TextBuilder)
    begin
        ScopeText.AppendLine(SetupModeScopeTxt);
    end;
}
