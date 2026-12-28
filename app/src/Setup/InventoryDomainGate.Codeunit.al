namespace Origo.Bifrost.Inventory;

using Origo.Bifrost;

/// <summary>
/// Shared IsEnabled gate. A type is enabled only when the caller has the required permission
/// and the company domain flag is on. A missing setup row counts as off.
/// </summary>
codeunit 10076922 "Inventory Domain Gate ori"
{
    Access = Internal;

    /// <summary>Reports whether the company switch and required native permissions allow this operation.</summary>
    procedure IsEnabled(Domain: Enum "Inventory Domain ori"; FilterTableNo: Integer; NeedWrite: Boolean; NeedPost: Boolean): Boolean
    var
        InventorySetup: Record "Inventory Setup ori";
    begin
        if not InventorySetup.IsDomainEnabled(Domain) then
            exit(false);
        exit(HasPermission(FilterTableNo, NeedWrite, NeedPost));
    end;

    /// <summary>Returns the permission refusal, which names the missing permission set and the next step (#368). The company domain switch only changes IsEnabled (Gunnar 18.11.2026, #36); execution is never refused for a turned-off domain.</summary>
    procedure AssertEnabled(var Argument: Record "Message Argument ori"; Domain: Enum "Inventory Domain ori"; FilterTableNo: Integer; NeedWrite: Boolean; NeedPost: Boolean): Boolean
    var
        PermissionDeniedErr: Label 'Permission denied for this inventory message type.', Comment = 'is-IS=Heimild hafnað fyrir þessa birgðaskilaboðategund.';
    begin
        if HasPermission(FilterTableNo, NeedWrite, NeedPost) then
            exit(true);
        Argument.RespondWithError(
            "Bifrost Error Code ori"::PermissionDenied, PermissionDeniedErr, '', '',
            RequiredPermissionSet(NeedWrite, NeedPost), PermissionNextStep(FilterTableNo, NeedWrite, NeedPost));
        exit(false);
    end;

    /// <summary>Returns the assignable permission set for the right that HasPermission checks. Posting comes first there, so it comes first here.</summary>
    local procedure RequiredPermissionSet(NeedWrite: Boolean; NeedPost: Boolean): Text
    var
        ReadSetTok: Label 'BIFROST Read ori', Locked = true;
        WriteSetTok: Label 'BIFROST Full ori', Locked = true;
        PostSetTok: Label 'BIFROST InvPost ori', Locked = true;
    begin
        if NeedPost then
            exit(PostSetTok);
        if NeedWrite then
            exit(WriteSetTok);
        exit(ReadSetTok);
    end;

    /// <summary>Tells the caller what to ask the administrator for. Reading and writing also need a Business Central right to the checked table.</summary>
    local procedure PermissionNextStep(FilterTableNo: Integer; NeedWrite: Boolean; NeedPost: Boolean): Text
    var
        RecRef: RecordRef;
        PostNextStepLbl: Label 'Ask your administrator for the permission set %1.', Comment = '%1 = permission set name; is-IS=Biddu kerfisstjóra um heimildasafnið %1.';
        ReadNextStepLbl: Label 'Ask your administrator for the permission set %1 and for a Business Central permission set that can read the table %2.', Comment = '%1 = permission set name, %2 = table caption; is-IS=Biddu kerfisstjóra um heimildasafnið %1 og um Business Central heimildasafn sem getur lesið töfluna %2.';
        WriteNextStepLbl: Label 'Ask your administrator for the permission set %1 and for a Business Central permission set that can change the table %2.', Comment = '%1 = permission set name, %2 = table caption; is-IS=Biddu kerfisstjóra um heimildasafnið %1 og um Business Central heimildasafn sem getur breytt töflunni %2.';
    begin
        if NeedPost then
            exit(StrSubstNo(PostNextStepLbl, RequiredPermissionSet(NeedWrite, NeedPost)));
        RecRef.Open(FilterTableNo);
        if NeedWrite then
            exit(StrSubstNo(WriteNextStepLbl, RequiredPermissionSet(NeedWrite, NeedPost), RecRef.Caption()));
        exit(StrSubstNo(ReadNextStepLbl, RequiredPermissionSet(NeedWrite, NeedPost), RecRef.Caption()));
    end;

    local procedure HasPermission(FilterTableNo: Integer; NeedWrite: Boolean; NeedPost: Boolean): Boolean
    var
        PostingGate: Codeunit "Inv. Posting Gate ori";
        RecRef: RecordRef;
    begin
        if NeedPost then
            exit(PostingGate.HasPostingPermission());
        RecRef.Open(FilterTableNo);
        if NeedWrite then
            exit(RecRef.WritePermission());
        exit(RecRef.ReadPermission());
    end;
}
