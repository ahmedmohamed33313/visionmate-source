from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [("accounts", "0001_initial")]

    operations = [
        migrations.AlterField(
            model_name="usersettings",
            name="high_contrast",
            field=models.BooleanField(default=False),
        ),
    ]
