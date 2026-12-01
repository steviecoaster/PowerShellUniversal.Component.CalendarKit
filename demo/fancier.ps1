$themes = @((Get-UDTheme) + (Get-UDChameleonTheme))
$appParameters = @{
    Title = 'Calendar'
    Content = {
        $calendarParameters = @{ Id = 'calendar1'; DefaultView = 'week' }
        New-UDManagedCalendar @calendarParameters
    }
    HeaderContent = {
        $pickerParameters = @{ Themes = $themes }
        New-UDThemePicker @pickerParameters
    }
}
New-UDApp @appParameters