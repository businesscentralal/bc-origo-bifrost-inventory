namespace Origo.Bifrost.Inventory.Test;

using Origo.Bifrost;

/// <summary>#426: no read on Inventory Setup and no granted execute on the status codeunit.</summary>
permissionset 97929 "Inv Status No Exec"
{
    Assignable = true;
    Caption = 'Inventory status no execute', Locked = true;
    IncludedPermissionSets = "BIFROST API ori";
    ExcludedPermissionSets = "Inv Status Excl Test";
}
