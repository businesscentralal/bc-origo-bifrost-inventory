namespace Origo.Bifrost.Inventory.Test;

using Origo.Bifrost;

/// <summary>#426: a caller without any permission set of this app, so without read on Inventory Setup.</summary>
permissionset 97927 "Inv Status No Read"
{
    Assignable = true;
    Caption = 'Inventory status no read', Locked = true;
    IncludedPermissionSets = "BIFROST API ori";
}
