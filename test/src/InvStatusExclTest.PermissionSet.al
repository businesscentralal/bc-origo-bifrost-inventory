namespace Origo.Bifrost.Inventory.Test;

using Origo.Bifrost.Inventory;

/// <summary>#426: the status codeunit of this app, excluded so that only its inherent execute right is left.</summary>
permissionset 97928 "Inv Status Excl Test"
{
    Assignable = false;
    Caption = 'Inventory status exclusion', Locked = true;
    Permissions = codeunit "Inventory App Status ori" = X;
}
