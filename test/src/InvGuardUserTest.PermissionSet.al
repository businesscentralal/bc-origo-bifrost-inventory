namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Foundation.AuditCodes;
using Microsoft.Inventory.Item;
using Origo.Bifrost;

/// <summary>
/// #389: a caller without any permission set of this app. "BIFROST API ori" is not extended by this app, but it has
/// Execute on every codeunit, so the data guards are taken out. The caller may write Reason Code, an unrelated table.
/// </summary>
permissionset 97931 "Inv Guard User Test"
{
    Assignable = true;
    Caption = 'Inventory data guard caller', Locked = true;
    IncludedPermissionSets = "BIFROST API ori";
    ExcludedPermissionSets = "Inv Guard Excl Test";
    Permissions =
        tabledata Item = RM,
        tabledata "Message Argument ori" = RIMD,
        tabledata "Reason Code" = RIMD;
}
